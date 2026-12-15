# frozen_string_literal: true

class Texture < ActiveRecord::Base
  include SupportTableData

  # attribute_guard is an optional integration. The without_attribute_guard appraisal runs the
  # specs without the gem to verify that nothing in the library depends on it being installed.
  if defined?(AttributeGuard)
    include AttributeGuard

    lock_attributes :label
  end

  add_support_table_data "textures.yml"
end
