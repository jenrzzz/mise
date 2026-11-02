require 'rails_helper'

# hob's door (docs/HOB.md): the manifest, the signature, and what a delivery
# gets back.
RSpec.describe "hob's sentinel", type: :request do
  let(:secret) { "s3cret" }
  let(:household) { Household.first_or_create!(name: "My Household") }

  around do |example|
    previous = ENV["HOB_WEBHOOK_SECRET"]
    ENV["HOB_WEBHOOK_SECRET"] = secret
    example.run
  ensure
    ENV["HOB_WEBHOOK_SECRET"] = previous
  end

  def deliver(name, arguments = {}, agent: "marley", secret: self.secret, body: nil, capability: name, timestamp: Time.now.to_i)
    body ||= JSON.generate(request: "01J8Z4", capability: capability, agent: agent, realm: "household",
                           arguments: arguments, reason: "spec", decided_by: "policy", mission: nil)
    post "/hob/capabilities/#{name}", params: body,
         headers: { "Content-Type" => "application/json", "Accept" => "application/json",
                    "X-Hob-Signature" => Sentinel::Signature.sign(secret: secret, body: body, timestamp: timestamp) }
    response.parsed_body
  end

  it "serves the manifest without a signature, and it names every capability with its schema" do
    get "/hob/capabilities"

    expect(response).to have_http_status(:ok)
    manifest = response.parsed_body
    expect(manifest["surface"]).to eq("mise")
    names = manifest["capabilities"].map { |c| c["name"] }
    expect(names).to match_array(Sentinel::Capabilities::HANDLERS.keys)
    expect(names).to all(start_with("mise."))
    manifest["capabilities"].each do |cap|
      expect(cap.keys).to contain_exactly("name", "description", "kind", "realm", "input_schema")
      expect(%w[read act]).to include(cap["kind"])
      expect(cap["realm"]).to eq("household")
      expect(cap["input_schema"]["additionalProperties"]).to be(false), cap["name"]
      expect(cap["description"].length).to be > 80, "#{cap['name']}: agents read these"
    end
    expect(manifest.to_json).not_to include(secret)
  end

  describe "signing (hob's PLUGINS.md, Phase 1b)" do
    let(:key) { "k" * 64 }

    around do |example|
      previous = ENV.to_h.slice("HOB_PLUGIN_KEY", "HOB_PLUGIN_ID", "HOB_PLUGIN_URL")
      ENV["HOB_PLUGIN_KEY"] = key
      ENV["HOB_PLUGIN_ID"] = "mise"
      ENV["HOB_PLUGIN_URL"] = "https://hob.test/"
      example.run
    ensure
      %w[HOB_PLUGIN_KEY HOB_PLUGIN_ID HOB_PLUGIN_URL].each { |name| previous.key?(name) ? ENV[name] = previous[name] : ENV.delete(name) }
      Sentinel::Announcement.transport = nil
    end

    it "signs the manifest it serves with the plugin key, bound to hob's nonce and the delivery secret mise holds" do
      get "/hob/capabilities", headers: { "X-Hob-Installation" => "mise", "X-Hob-Nonce" => "n1" }

      header = response.headers["X-Hob-Manifest-Signature"]
      rev = header[/\Arev=(\d+),/, 1]
      kid = OpenSSL::Digest::SHA256.hexdigest("hob-delivery-key.v1\n#{secret}")[0, 16]
      payload = [ "hob-manifest.v1", "mise", rev, "n1", kid, response.body ].join("\n")
      expect(header).to eq("rev=#{rev},kid=#{kid},v1=#{OpenSSL::HMAC.hexdigest('SHA256', key, payload)}")
      expect(rev.to_i).to eq(Sentinel.revision)
      expect(response.body).not_to include(key)
    end

    it "serves it unsigned without a nonce, or before hob has handed over a key" do
      get "/hob/capabilities"
      expect(response.headers["X-Hob-Manifest-Signature"]).to be_nil

      ENV["HOB_PLUGIN_KEY"] = ""
      get "/hob/capabilities", headers: { "X-Hob-Nonce" => "n1" }
      expect(response.headers["X-Hob-Manifest-Signature"]).to be_nil
      expect(response).to have_http_status(:ok)
    end

    it "announces itself to hob, signed" do
      sent = nil
      Sentinel::Announcement.transport = ->(url, body, headers) { sent = [ url, body, headers ]; [ "202", "{}" ] }

      expect(Sentinel::Announcement.call).to be(true)
      url, body, headers = sent
      expect(url).to eq("https://hob.test/v1/plugins/announce")
      t = headers["X-Hob-Signature"][/\At=(\d+),/, 1]
      expected = OpenSSL::HMAC.hexdigest("SHA256", key, [ "hob-announce.v1", "mise", t, body ].join("\n"))
      expect(headers).to include("X-Hob-Installation" => "mise", "X-Hob-Signature" => "t=#{t},v1=#{expected}")

      Sentinel::Announcement.transport = ->(*) { [ "401", '{"error":"no"}' ] }
      expect(Sentinel::Announcement.call).to be(false)
      ENV["HOB_PLUGIN_URL"] = ""
      expect(Sentinel::Announcement.call).to be(false)
    end
  end

  it "verifies a delivery hob signed with both the old and the new secret while it rotates" do
    body = JSON.generate(request: "01J8Z4", capability: "mise.recipes", agent: "marley", realm: "household",
                         arguments: {}, reason: "spec", decided_by: "policy", mission: nil)
    t = Time.now.to_i
    old = Sentinel::Signature.sign(secret: "old", body: body, timestamp: t)
    new = Sentinel::Signature.sign(secret: secret, body: body, timestamp: t)
    both = "#{new},#{old.sub(/\At=\d+,/, '')}"
    post "/hob/capabilities/mise.recipes", params: body,
         headers: { "Content-Type" => "application/json", "X-Hob-Signature" => both }
    expect(response).to have_http_status(:ok), "the new secret's v1 is not the last one here"
  end

  it "runs a signed delivery against the household and answers the capability's result" do
    create(:recipe, household: household, title: "Weeknight Chili")

    result = deliver("mise.recipes", { "q" => "chili" })

    expect(response).to have_http_status(:ok)
    expect(result["recipes"].map { |r| r["title"] }).to eq([ "Weeknight Chili" ])
    expect(result["notice"]).to eq(Sentinel::NOTICE)
  end

  it "turns away a delivery that does not verify: wrong secret, altered body, stale timestamp, no signature" do
    deliver("mise.recipes", secret: "wrong")
    expect(response).to have_http_status(:unauthorized)

    body = JSON.generate(capability: "mise.recipes", agent: "marley", arguments: {})
    post "/hob/capabilities/mise.recipes", params: body + " ",
         headers: { "Content-Type" => "application/json", "X-Hob-Signature" => Sentinel::Signature.sign(secret: secret, body: body) }
    expect(response).to have_http_status(:unauthorized)

    deliver("mise.recipes", timestamp: Time.now.to_i - 3600)
    expect(response).to have_http_status(:unauthorized)

    post "/hob/capabilities/mise.recipes", params: body, headers: { "Content-Type" => "application/json" }
    expect(response).to have_http_status(:unauthorized)
  end

  it "is not open at all until hob has set the secret" do
    ENV["HOB_WEBHOOK_SECRET"] = ""

    deliver("mise.recipes", secret: "")

    expect(response).to have_http_status(:service_unavailable)
    expect(response.parsed_body["error"]).to include("HOB_WEBHOOK_SECRET")
  end

  it "answers a capability it does not offer with 404, and a delivery posted to the wrong door with 422" do
    deliver("mise.oven.preheat")
    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body["error"]).to include("mise.oven.preheat")

    deliver("mise.recipes", capability: "mise.plan")
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it "maps the capability's errors onto statuses hob reads as the caller's mistake, not there, or unavailable" do
    deliver("mise.recipe.get", { "id" => 999 })
    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body["error"]).to eq("no recipe with id 999")

    deliver("mise.plan.add", {})
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body["error"]).to eq("recipe_id or note is required")

    deliver("mise.plan.add", { "note" => "leftovers", "date" => "Tuesday" })
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body["error"]).to include("must be a date")

    allow(AIGateway).to receive(:configured?).and_return(false)
    deliver("mise.chefs.ask", { "message" => "hi" })
    expect(response).to have_http_status(:service_unavailable)
  end

  it "records who asked on what it writes" do
    deliver("mise.preference.record", { "member" => "tessa", "kind" => "craving", "subject" => "pickles" }, agent: "marley")

    expect(response).to have_http_status(:ok)
    expect(household.preferences.last.source).to eq("hob:marley")
  end
end
