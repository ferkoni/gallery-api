class ImagePolicy < ApplicationPolicy
  def index?   = true
  def show?    = record.user == user
  def url?     = record.user == user # same ownership rule as show
  def create?  = true
  def destroy? = record.user == user
end
