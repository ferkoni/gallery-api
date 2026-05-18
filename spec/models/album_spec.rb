require "rails_helper"

RSpec.describe Album, type: :model do
  describe "validations" do
    it { should validate_presence_of(:name) }
    it { should belong_to(:user) }
  end
end
