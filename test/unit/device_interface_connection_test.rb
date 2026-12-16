require_relative '../test_plugin_helper'

module ForemanDatacenter
  class DeviceInterfaceConnectionTest < ActiveSupport::TestCase
    # The connections of the fixtures join two interfaces of the same device, so these tests build
    # their own between interface 4 (device 1) and interface 8 (device 2).
    def build_connection(overrides = {})
      ForemanDatacenter::DeviceInterfaceConnection.new({ interface_a: 4, interface_b: 8, connection_status: :connected }.merge(overrides))
    end

    test 'the first and second device are those of the first and second interface' do
      connection = build_connection

      assert_equal ForemanDatacenter::Device.find(1), connection.first_device
      assert_equal ForemanDatacenter::Device.find(2), connection.second_device
    end

    test 'the second rack and site follow the second device' do
      connection = build_connection

      assert_equal connection.second_device.rack, connection.second_rack
      assert_equal connection.second_rack.site, connection.second_site
    end

    test 'an interface cannot be connected to itself' do
      connection = build_connection(interface_a: 4, interface_b: 4)

      refute connection.valid?
      assert connection.errors[:interface_b].present?
    end

    test 'both interfaces are required' do
      refute build_connection(interface_a: nil).valid?
      refute build_connection(interface_b: nil).valid?
    end

    test 'a connection is either connected or planned' do
      connection = build_connection
      connection.save!

      connection.planned!
      assert connection.reload.planned?

      connection.connected!
      assert connection.reload.connected?
    end

    test 'an interface knows its connection' do
      # new interfaces: every interface of the fixtures is already connected
      first = ForemanDatacenter::DeviceInterface.create!(device_id: 1, name: 'extra-a', form_factor: 'Virtual')
      second = ForemanDatacenter::DeviceInterface.create!(device_id: 2, name: 'extra-b', form_factor: 'Virtual')
      connection = ForemanDatacenter::DeviceInterfaceConnection.create!(interface_a: first.id, interface_b: second.id, connection_status: :connected)

      assert_equal connection, first.connection
      assert_equal connection, second.connection
    end
  end
end
