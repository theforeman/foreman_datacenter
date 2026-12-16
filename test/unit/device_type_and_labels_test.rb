require_relative '../test_plugin_helper'

module ForemanDatacenter
  class DeviceTypeAndLabelsTest < ActiveSupport::TestCase
    def build_type(overrides = {})
      ForemanDatacenter::DeviceType.new({ manufacturer_id: 1, model: 'apitest-model', u_height: 1, subdevice_role: 'None' }.merge(overrides))
    end

    test 'a child device type must be 0U' do
      type = build_type(subdevice_role: 'Child', u_height: 1)

      refute type.valid?
      assert_includes type.errors[:u_height], 'Child device types must be 0U'
    end

    test 'a child device type of 0U is valid' do
      assert build_type(subdevice_role: 'Child', u_height: 0).valid?
    end

    test 'a parent or standalone device type can have any height' do
      assert build_type(subdevice_role: 'Parent', u_height: 10).valid?
      assert build_type(subdevice_role: 'None', u_height: 2).valid?
    end

    test 'only the known parent/child roles are accepted' do
      refute build_type(subdevice_role: 'Grandparent').valid?
    end

    test 'parent? and child? follow the role' do
      assert build_type(subdevice_role: 'Parent').parent?
      assert build_type(subdevice_role: 'Child', u_height: 0).child?
      refute build_type(subdevice_role: 'None').parent?
    end

    test 'every model of the plugin has a label (Foreman views call to_label on records)' do
      {
        ForemanDatacenter::Site => 'site_1',
        ForemanDatacenter::Manufacturer => 'manufacturer_1',
        ForemanDatacenter::DeviceRole => 'device_role_1',
        ForemanDatacenter::DeviceType => nil,
        ForemanDatacenter::Rack => nil,
        ForemanDatacenter::RackGroup => nil
      }.each do |model, expected|
        record = model.first
        assert record.respond_to?(:to_label), "#{model} has no to_label"
        assert_equal expected, record.to_label if expected
        assert record.to_label.present?, "#{model}#to_label is blank"
      end
    end

    test 'a record without a name is labelled by its type and id' do
      connection = ForemanDatacenter::DeviceInterfaceConnection.first

      assert_equal "Device interface connection ##{connection.id}", connection.to_label
    end

    test 'all models of the plugin inherit from the plugin base class built on Foreman ApplicationRecord' do
      models = Dir[File.expand_path('../../app/models/foreman_datacenter/*.rb', __dir__)]
               .map { |file| File.basename(file, '.rb') }
               .reject { |name| name == 'application_record' }
               .map { |name| "ForemanDatacenter::#{name.camelize}".constantize }
               .select { |klass| klass.is_a?(Class) && klass < ActiveRecord::Base }

      assert models.size >= 20
      models.each do |model|
        assert model < ForemanDatacenter::ApplicationRecord, "#{model} should inherit from ForemanDatacenter::ApplicationRecord"
      end
      assert ForemanDatacenter::ApplicationRecord < ::ApplicationRecord
    end
  end
end
