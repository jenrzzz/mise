require "rails_helper"

# Archiving, picking back up and clearing conversations, on the site and
# through the API the iOS app speaks.
RSpec.describe "Chat history", type: :request do
  include ActiveJob::TestHelper

  let(:recipe) { create(:recipe, household: household, title: "Chili") }
  let(:chat) { ChatSession.for_context(household, nil) }

  def say(session, text) = session.chat_messages.create!(role: "user", content: text)
  def json = response.parsed_body

  describe "on the site" do
    before do
      cook
      sign_in
    end

    it "archives a conversation, starts afresh, and picks it back up" do
      say(chat, "Leftover chicken?")
      post "/chat_sessions/#{chat.id}/archive"
      expect(response).to redirect_to("/chat")
      follow_redirect!
      expect(response.body).to include("Archived chats (1)")
      expect(response.body).not_to include("Leftover chicken?")

      get "/chat/archive"
      expect(response.body).to include("Leftover chicken?", "1 message ")
      get "/chat/archive/#{chat.id}"
      expect(response.body).to include("Leftover chicken?", "Pick it back up")

      say(ChatSession.for_context(household, nil), "Something newer")
      post "/chat_sessions/#{chat.id}/restore"
      follow_redirect!
      expect(response.body).to include("Leftover chicken?")
      expect(household.chat_sessions.archived.with_opening.map(&:opening)).to eq([ "Something newer" ])
    end

    it "clears one conversation and leaves the rest" do
      about = ChatSession.for_context(household, recipe)
      say(about, "Dairy-free?")
      say(chat, "Dinner?")
      delete "/chat_sessions/#{about.id}"
      expect(response).to redirect_to("/chat?context_id=#{recipe.id}&context_type=recipe")
      expect(ChatMessage.pluck(:content)).to eq([ "Dinner?" ])

      delete "/chat_sessions/#{about.id}"
      expect(flash[:alert]).to include("already gone")
    end

    it "deletes from the archive" do
      say(chat, "Dinner?")
      chat.archive!
      delete "/chat_sessions/#{chat.id}"
      expect(response).to redirect_to("/chat/archive")
      expect(ChatSession.exists?(chat.id)).to be(false)
      get "/chat/archive"
      expect(response.body).to include("Nothing archived")
    end

    it "takes a message from a page left open into the conversation that replaced it" do
      about = ChatSession.for_context(household, recipe)
      about.destroy!
      post "/chat_sessions/#{about.id}/chat_messages?context_type=recipe&context_id=#{recipe.id}",
           params: { chat_message: { content: "Still there?" } }, as: :turbo_stream
      expect(response).to redirect_to("/chat?context_id=#{recipe.id}&context_type=recipe")
      expect(ChatSession.for_context(household, recipe).chat_messages.pluck(:content)).to eq([ "Still there?" ])
    end

    it "only reads a conversation whose recipe is gone, under the name it had" do
      about = ChatSession.for_context(household, recipe)
      say(about, "Dairy-free?")
      about.archive!
      recipe.destroy!
      get "/chat/archive/#{about.id}"
      expect(response.body).to include("About Chili", "Dairy-free?")
      expect(response.body).not_to include("Pick it back up")
      post "/chat_sessions/#{about.id}/restore"
      expect(about.reload).to be_archived
    end

    it "leaves agents' consultations and other households alone" do
      others = [ ChatSession.open_consultation(household, agent: "marley"), create(:chat_session, household: create(:household)) ]
      others.each do |session|
        say(session, "Private")
        post "/chat_sessions/#{session.id}/archive"
        delete "/chat_sessions/#{session.id}"
        expect(session.reload).not_to be_archived
      end
    end
  end

  describe "through the API" do
    let(:headers) { api_headers }

    it "archives, lists, reads, restores and deletes" do
      say(chat, "Leftover chicken?")
      post "/api/v1/chats/#{chat.id}/archive", headers: headers
      expect(response).to have_http_status(:no_content)
      get "/api/v1/chat", headers: headers
      expect(json).to include("messages" => [], "archived" => false)
      expect(json["id"]).not_to eq(chat.id)

      get "/api/v1/chat_archives", headers: headers
      expect(json["archives"]).to contain_exactly(a_hash_including("id" => chat.id, "title" => "Kitchen chat", "opening" => "Leftover chicken?", "message_count" => 1))
      get "/api/v1/chat_archives/#{chat.id}", headers: headers
      expect(json).to include("archived" => true, "restorable" => true)

      post "/api/v1/chats/#{chat.id}/restore", headers: headers
      expect(json).to include("id" => chat.id, "archived" => false)
      get "/api/v1/chat", headers: headers
      expect(json["id"]).to eq(chat.id)

      delete "/api/v1/chats/#{chat.id}", headers: headers
      expect(response).to have_http_status(:no_content)
      delete "/api/v1/chats/#{chat.id}", headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it "won't restore a conversation about nothing, or touch a consultation" do
      about = ChatSession.for_context(household, recipe)
      say(about, "Dairy-free?")
      about.archive!
      recipe.destroy!
      post "/api/v1/chats/#{about.id}/restore", headers: headers
      expect(response).to have_http_status(:unprocessable_content)

      consult = ChatSession.open_consultation(household, agent: "marley")
      delete "/api/v1/chats/#{consult.id}", headers: headers
      expect(response).to have_http_status(:not_found)
    end
  end

  it "doesn't archive a conversation nobody has started" do
    chat.archive!
    expect(chat).not_to be_archived
  end

  describe "while the chefs are talking" do
    it "drops a reply to a conversation that was cleared" do
      say(chat, "Dinner?")
      allow_any_instance_of(Companions::Responder).to receive(:respond!) do
        ChatSession.find(chat.id).destroy!
        chat.chat_messages.create!(role: "assistant", content: "Soup.")
      end
      expect { CompanionReplyJob.perform_now(chat.id) }.not_to raise_error
      expect { CompanionReplyJob.perform_now(chat.id) }.not_to raise_error
      expect(ChatMessage.count).to eq(0)
    end

    it "finishes a reply in the conversation it was asked in, archived or not" do
      stub_ai_gateway!("[maggie]\nSoup.")
      say(chat, "Dinner?")
      chat.archive!
      CompanionReplyJob.perform_now(chat.id)
      expect(chat.chat_messages.pluck(:content)).to eq([ "Dinner?", "Soup." ])
    end
  end
end
