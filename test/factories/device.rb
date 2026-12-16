FactoryBot.define do
  factory :device, :class => ForemanDatacenter::Device do
    sequence(:name) {|n| "device-#{n}"}
    # a device needs a type, a role and a rack
    association :device_type
    association :device_role
    association :rack
  end
end
