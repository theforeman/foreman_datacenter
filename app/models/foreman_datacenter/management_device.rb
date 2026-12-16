module ForemanDatacenter
  class ManagementDevice < ForemanDatacenter::ApplicationRecord
    include ScopedSearchExtensions
    include Authorizable
    include Encryptable

    # The console password is stored encrypted (Foreman's encryption key); the getter decrypts it
    encrypts :password

    belongs_to :device, :class_name => 'ForemanDatacenter::Device'

    validates :console_url, presence: true, length: { maximum: 255 }

    scoped_search on: :login, complete_value: true, default_order: true

    def to_label
      console_url
    end
  end
end
