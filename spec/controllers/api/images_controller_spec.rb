require "rails_helper"

RSpec.describe Api::ImagesController, type: :controller do
  let(:user) { create(:user) }
  let(:other_user) { create(:user) }
  let(:album) { create(:album, user: user) }
  let(:credential) { instance_double(S3Credential, persisted?: true) }

  before { allow_any_instance_of(User).to receive(:s3_credential).and_return(credential) }

  describe "GET #index" do
    before { sign_in user }

    it "returns http ok" do
      get :index, as: :json
      expect(response).to have_http_status(:ok)
    end

    it "returns only the current user's images" do
      own = create_list(:image, 2, user: user, album: album)
      other_album = create(:album, user: other_user)
      create(:image, user: other_user, album: other_album)

      get :index, as: :json

      ids = JSON.parse(response.body).dig("data").map { |i| i["id"].to_i }
      expect(ids).to match_array(own.map(&:id))
    end

    it "filters by album_id when provided" do
      other_album = create(:album, user: user)
      image_in = create(:image, user: user, album: album)
      create(:image, user: user, album: other_album)

      get :index, params: { album_id: album.id }, as: :json

      ids = JSON.parse(response.body).dig("data").map { |i| i["id"].to_i }
      expect(ids).to eq([ image_in.id ])
    end

    context "without a token" do
      before { sign_out user }

      it "returns http unauthorized" do
        get :index, as: :json
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe "GET #show" do
    before { sign_in user }

    let(:image) { create(:image, user: user, album: album) }

    it "returns http ok" do
      get :show, params: { id: image.id }, as: :json
      expect(response).to have_http_status(:ok)
    end

    it "returns 403 for another user's image" do
      other_album = create(:album, user: other_user)
      other_image = create(:image, user: other_user, album: other_album)
      get :show, params: { id: other_image.id }, as: :json
      expect(response).to have_http_status(:forbidden)
    end

    context "without a token" do
      before { sign_out user }

      it "returns http unauthorized" do
        get :show, params: { id: image.id }, as: :json
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe "POST #create" do
    before { sign_in user }

    let(:image) { create(:image, user: user, album: album) }
    let(:success_result) do
      Images::Result.new(success?: true, record: image, error: nil)
    end
    let(:failure_result) do
      Images::Result.new(success?: false, record: nil, error: "File type not allowed. Accepted: JPEG, PNG, WebP, GIF")
    end

    context "when the service succeeds" do
      before { allow(Images::Upload).to receive(:call).and_return(success_result) }

      it "returns http created" do
        post :create, params: { image: { file: "stub", title: "Beach", album_id: album.id } }, as: :json
        expect(response).to have_http_status(:created)
      end

      it "renders the image data" do
        post :create, params: { image: { file: "stub", title: "Beach", album_id: album.id } }, as: :json
        json = JSON.parse(response.body)
        expect(json.dig("data", "attributes", "title")).to eq(image.title)
      end
    end

    context "when the service fails" do
      before { allow(Images::Upload).to receive(:call).and_return(failure_result) }

      it "returns http unprocessable content" do
        post :create, params: { image: { file: "stub", title: "Beach", album_id: album.id } }, as: :json
        expect(response).to have_http_status(:unprocessable_content)
      end

      it "renders the error message" do
        post :create, params: { image: { file: "stub", title: "Beach", album_id: album.id } }, as: :json
        json = JSON.parse(response.body)
        expect(json["errors"]).to include("File type not allowed")
      end
    end

    context "without a token" do
      before { sign_out user }

      it "returns http unauthorized" do
        post :create, params: { image: { file: "stub", album_id: album.id } }, as: :json
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe "GET #url" do
    before { sign_in user }

    let(:image) { create(:image, user: user, album: album) }

    context "when the owner requests the URL" do
      before do
        allow(credential).to receive(:presigned_get_url).and_return(
          "https://my-bucket.s3.us-east-1.amazonaws.com/albums/1/uuid/photo.jpg?sig=abc"
        )
      end

      it "returns http ok" do
        get :url, params: { id: image.id }, as: :json
        expect(response).to have_http_status(:ok)
      end

      it "returns a url key in the response" do
        get :url, params: { id: image.id }, as: :json
        json = JSON.parse(response.body)
        expect(json["url"]).to start_with("https://")
      end
    end

    context "when a non-owner requests the URL" do
      before { sign_in other_user }

      it "returns http forbidden" do
        get :url, params: { id: image.id }, as: :json
        expect(response).to have_http_status(:forbidden)
      end
    end

    context "when the user has no S3 credentials" do
      # Override the top-level stub to simulate missing credentials.
      before { allow_any_instance_of(User).to receive(:s3_credential).and_return(nil) }

      it "returns http not found" do
        get :url, params: { id: image.id }, as: :json
        expect(response).to have_http_status(:not_found)
      end
    end

    context "without a token" do
      before { sign_out user }

      it "returns http unauthorized" do
        get :url, params: { id: image.id }, as: :json
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe "DELETE #destroy" do
    before { sign_in user }

    let!(:image) { create(:image, user: user, album: album) }
    let(:success_result) { Images::Result.new(success?: true, record: nil, error: nil) }
    let(:failure_result) { Images::Result.new(success?: false, record: nil, error: "Could not delete image from S3: access denied") }

    context "when the service succeeds" do
      before { allow(Images::Destroy).to receive(:call).and_return(success_result) }

      it "returns http no content" do
        delete :destroy, params: { id: image.id }, as: :json
        expect(response).to have_http_status(:no_content)
      end
    end

    context "when the service fails" do
      before { allow(Images::Destroy).to receive(:call).and_return(failure_result) }

      it "returns http unprocessable content" do
        delete :destroy, params: { id: image.id }, as: :json
        expect(response).to have_http_status(:unprocessable_content)
      end

      it "renders the error message" do
        delete :destroy, params: { id: image.id }, as: :json
        json = JSON.parse(response.body)
        expect(json["errors"]).to include("Could not delete image from S3")
      end
    end

    context "when a non-owner attempts destroy" do
      before { sign_in other_user }

      it "returns http forbidden" do
        delete :destroy, params: { id: image.id }, as: :json
        expect(response).to have_http_status(:forbidden)
      end
    end

    context "without a token" do
      before { sign_out user }

      it "returns http unauthorized" do
        delete :destroy, params: { id: image.id }, as: :json
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end
end
