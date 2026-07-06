require 'rails_helper'

RSpec.describe ChatMessagesController, type: :controller do
  render_views

  let(:household) { Household.first_or_create!(name: "My Household") }
  let(:session) { create(:chat_session, household: household) }

  describe "POST #create" do
    it "saves the user message and enqueues the companion reply" do
      expect {
        post :create, params: { chat_session_id: session.id, chat_message: { content: "What's for dinner?" } },
                      format: :turbo_stream
      }.to have_enqueued_job(CompanionReplyJob).with(session.id)

      message = session.chat_messages.last
      expect(message.role).to eq("user")
      expect(message.content).to eq("What's for dinner?")
    end

    it "responds with the user message and a typing indicator" do
      post :create, params: { chat_session_id: session.id, chat_message: { content: "hello" } },
                    format: :turbo_stream

      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include("hello")
      expect(response.body).to include("chat-streaming")
    end

    it "ignores blank messages" do
      expect {
        post :create, params: { chat_session_id: session.id, chat_message: { content: "  " } }
      }.not_to have_enqueued_job(CompanionReplyJob)

      expect(response).to redirect_to(chat_path)
    end
  end
end
