module ForemanDatacenter
  # Base class for all models of this plugin.
  #
  # Inheriting from Foreman's own ApplicationRecord (instead of ActiveRecord::Base)
  # gives the models the standard Foreman model mixins such as HostMix (belongs_to_host).
  class ApplicationRecord < ::ApplicationRecord
    self.abstract_class = true

    # Foreman's views and helpers call #to_label on records; core no longer provides
    # a generic implementation, so fall back to the name when there is one.
    def to_label
      return name if respond_to?(:name) && name.present?

      "#{self.class.name.demodulize.underscore.humanize} ##{id}"
    end
  end
end
