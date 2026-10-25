require "rails_helper"

# The iOS app (ios/) marks its user agent; the layout hands navigation to the
# app's native tab bar.
RSpec.describe "iOS shell", type: :request do
  let(:shell_agent) do
    "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 " \
      "(KHTML, like Gecko) Mobile/15E148 MiseShell/0.1.0"
  end

  it "marks the page for the app" do
    get recipes_path, headers: { "User-Agent" => shell_agent }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('<html class="mise-shell">')
  end

  it "leaves the page alone in a browser" do
    get recipes_path, headers: { "User-Agent" => shell_agent.sub(" MiseShell/0.1.0", "") }

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include("mise-shell")
  end
end
