# frozen_string_literal: true

class Texture < ActiveRecord::Base
  include SupportTableData
  include AttributeGuard

  lock_attributes :label

  add_support_table_data "textures.yml"
end
