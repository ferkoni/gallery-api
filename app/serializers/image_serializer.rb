class ImageSerializer
  include JSONAPI::Serializer
  attributes :id, :title, :s3_key, :album_id, :created_at
end
