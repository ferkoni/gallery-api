class ImageSerializer
  include JSONAPI::Serializer
  attributes :id, :title, :s3_key, :album_id, :created_at

  attribute :url do |object, params|
    params[:credential]&.presigned_get_url(object.s3_key)
  end
end
