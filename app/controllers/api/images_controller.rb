class Api::ImagesController < ApplicationController
  include BaseApi

  before_action :authorize_resource!, only: %i[show url destroy]

  # POST /api/images
  # Expects multipart/form-data with:
  #   image[file]      — the file itself
  #   image[title]     — display name (optional, defaults to filename)
  #   image[album_id]  — which album to file it under
  def create
    result = Images::Upload.call(
      user: current_user,
      credential: current_user.s3_credential,
      file: params.require(:image).require(:file),
      title: params.dig(:image, :title),
      album_id: params.dig(:image, :album_id)
    )

    if result.success?
      render json: serializer.new(result.record).serializable_hash.to_json, status: :created
    else
      render json: { errors: result.error }, status: :unprocessable_content
    end
  end

  # GET /api/images/:id/url
  # Returns a short-lived presigned GET URL for the image.
  # The bucket is private, so the frontend must request this URL to display the image.
  # The URL expires in 1 hour — the frontend should not cache it beyond that.
  def url
    credential = current_user.s3_credential
    raise ActiveRecord::RecordNotFound, "No S3 credentials on file" unless credential&.persisted?

    render json: { url: credential.presigned_get_url(resource.s3_key) }
  end

  # DELETE /api/images/:id
  # Delegates to Images::Destroy, which deletes the S3 object first and
  # only then destroys the DB record. If S3 fails the DB record is untouched
  # and a 422 is returned. If S3 succeeds but DB destroy fails (near-impossible),
  # the s3_key is logged and a 422 is returned. Missing credentials → 422.
  def destroy
    result = Images::Destroy.call(
      image: resource,
      credential: current_user.s3_credential
    )

    if result.success?
      render json: {}, status: :no_content
    else
      render json: { errors: result.error }, status: :unprocessable_content
    end
  end

  protected

  # Scoped to the current user; optionally filtered by album.
  def resources
    scope = Image.with_user(current_user).order(created_at: :desc)
    scope = scope.where(album_id: params[:album_id]) if params[:album_id]
    scope
  end

  def model_name = Image
  def serializer = ImageSerializer
  def resource_params = params.require(:image).permit(:title, :s3_key, :album_id)
  def new_resource_params = resource_params.merge(user: current_user)
end
