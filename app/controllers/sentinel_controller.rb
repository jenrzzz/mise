# hob's door into mise (docs/HOB.md). Not a browser endpoint: no session, no
# CSRF, no browser check, and no key of mise's own. Every POST is a delivery
# from hob's sentinel, signed with the secret hob:surface:register set on
# this app; a delivery that does not verify is turned away before the body
# is read as anything.
#
#   GET  /hob/capabilities         the manifest hob registers from, signed once hob
#                                  has set HOB_PLUGIN_KEY (X-Hob-Manifest-Signature)
#   POST /hob/capabilities/:name   a delivery: { request, capability, agent, realm, arguments, reason, decided_by, mission }
#                                  → 200 the capability's result   (becomes the sentinel request's result)
#                                  → 4xx/5xx { error }              (fails it, with the message)
class SentinelController < ActionController::API
  before_action :connected!, only: :call
  before_action :verify_signature!, only: :call

  # Signed with mise's plugin key once hob has handed it one, so hob can
  # tell this manifest is mise's and not whoever answers at this address.
  def index
    body = JSON.generate(Sentinel::Capabilities.manifest)
    nonce = request.headers["X-Hob-Nonce"].to_s
    if Sentinel.signing? && nonce.present?
      response.headers["X-Hob-Manifest-Signature"] = Sentinel::PluginSignature.manifest(body: body, nonce: nonce)
    end
    render json: body
  end

  def call
    delivery = parse_delivery
    name = params[:name].to_s
    if delivery["capability"].present? && delivery["capability"] != name
      return render json: { error: "delivery is for #{delivery['capability']}, posted to #{name}" }, status: :unprocessable_entity
    end

    handler = Sentinel::Capabilities.handler(name)
    return render json: { error: "mise offers no capability named #{name.inspect}" }, status: :not_found if handler.nil?

    Rails.logger.info("sentinel: #{delivery['agent'] || 'hob'} asked #{name} (request #{delivery['request'] || '-'})")
    render json: handler.new(current_household, delivery["arguments"], delivery).call
  rescue Sentinel::NotFound => e
    render json: { error: e.message }, status: :not_found
  rescue Sentinel::Unavailable => e
    render json: { error: e.message }, status: :service_unavailable
  rescue Sentinel::Error, ActiveRecord::RecordInvalid, ActiveRecord::RecordNotFound, ArgumentError => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  private

  def connected!
    return if Sentinel.connected?

    render json: { error: "mise is not connected to hob: HOB_WEBHOOK_SECRET is not set" }, status: :service_unavailable
  end

  def verify_signature!
    return if Sentinel::Signature.verify(secret: Sentinel.secret, signature: request.headers["X-Hob-Signature"],
                                         body: request.raw_post)

    render json: { error: "signature does not verify" }, status: :unauthorized
  end

  def parse_delivery
    data = JSON.parse(request.raw_post.presence || "{}")
    raise Sentinel::Error, "the delivery is not a JSON object" unless data.is_a?(Hash)

    data
  rescue JSON::ParserError
    raise Sentinel::Error, "the delivery is not JSON"
  end

  # For MVP, a single default household, as ApplicationController has it.
  def current_household
    @current_household ||= Household.first_or_create!(name: "My Household")
  end
end
