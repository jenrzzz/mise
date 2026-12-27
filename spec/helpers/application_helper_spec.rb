require 'rails_helper'

RSpec.describe ApplicationHelper, type: :helper do
  describe "#companion_text" do
    it "shows the Markdown the companions write" do
      html = helper.companion_text("Try **this**, *gently*:\n- one\n- two\n\n2 * 3 * 4")
      expect(html).to eq("<p>Try <strong>this</strong>, <em>gently</em>:</p><ul><li>one</li><li>two</li></ul><p>2 * 3 * 4</p>")
    end

    it "escapes everything else" do
      html = helper.companion_text("**<script>alert(1)</script>**\n\n- <img src=x onerror=alert(1)>")
      expect(html).to be_html_safe
      expect(html).not_to match(/<script|<img/)
    end
  end

  it "writes minutes as hours when there are enough of them" do
    expect([ 45, 60, 95 ].map { |minutes| helper.minutes_text(minutes) }).to eq([ "45 min", "1 hr", "1 hr 35 min" ])
  end
end
