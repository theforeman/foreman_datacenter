require_relative '../test_plugin_helper'

module ForemanDatacenter
  class DeviceTest < ActiveSupport::TestCase
    PARENT_TYPE = 2 # has two bay templates, two interface templates and two power port templates
    CHILD_TYPE = 3  # u_height 0

    def create_device(overrides = {})
      ForemanDatacenter::Device.create!({ name: 'test-device', device_type_id: PARENT_TYPE, device_role_id: 1, rack_id: 1 }.merge(overrides))
    end

    test 'to_label is the name' do
      assert_equal 'Device1DT1_DR1_NONE', ForemanDatacenter::Device.find(1).to_label
    end

    test 'a device needs a name, a type, a role and a rack' do
      device = ForemanDatacenter::Device.new
      refute device.valid?
      %i[name device_type_id device_role_id rack_id].each do |attribute|
        assert device.errors[attribute].present?, "expected an error on #{attribute}"
      end
    end

    test 'the position must be an integer' do
      refute ForemanDatacenter::Device.new(name: 'x', device_type_id: 1, device_role_id: 1, rack_id: 1, position: 1.5).valid?
    end

    test 'a device does not need a Foreman host' do
      device = create_device

      assert_nil device.host
      assert device.valid?
    end

    test 'a device can be linked to a Foreman host' do
      host = FactoryBot.create(:host)
      device = create_device(host_id: host.id)

      assert_equal host, device.reload.host
    end

    test 'the interfaces of the linked host are imported when the device is created' do
      host = FactoryBot.create(:host)
      device = create_device(device_type_id: 1, host_id: host.id)

      macs = device.interfaces.map(&:mac_address)
      assert_includes macs, host.primary_interface.mac
    end

    test 'creating a device creates its bays from the templates of the device type, in order' do
      device = create_device

      expected = ForemanDatacenter::DeviceBayTemplate.where(device_type_id: PARENT_TYPE).order(:id).map(&:name)
      assert_equal 2, expected.size
      assert_equal expected, device.device_bays.map(&:name)
    end

    test 'creating a device creates its interfaces and power ports from the templates' do
      device = create_device

      assert_equal %w[IfTpl1_DT2_PARENT MgmtIfTpl2_DT2_PARENT], device.interfaces.order(:id).map(&:name)
      assert_equal %w[PowerPortTpl1_DT2_PARENT PowerPortTpl2_DT2_PARENT], device.power_ports.order(:id).map(&:name)
      assert_equal [true], device.interfaces.where(name: 'MgmtIfTpl2_DT2_PARENT').map(&:mgmt_only)
    end

    test 'a device type that is not a parent gets no bays' do
      assert_empty create_device(device_type_id: 1).device_bays
    end

    test 'bays keep their position whether they are populated or not' do
      device = ForemanDatacenter::Device.find(3)
      bay_ids = device.device_bays.map(&:id)
      assert_equal bay_ids.sort, bay_ids

      first_bay, second_bay = device.device_bays.to_a
      # the first bay is populated in the fixtures: empty it and fill the second one
      first_bay.update!(installed_device_id: nil)
      second_bay.update!(installed_device_id: 5)

      assert_equal bay_ids, ForemanDatacenter::Device.find(3).device_bays.map(&:id)
    end

    test 'a parent device knows that it is a parent' do
      assert ForemanDatacenter::Device.find(3).parent?
      refute ForemanDatacenter::Device.find(1).parent?
    end

    test 'a device can be installed in a bay of a parent device' do
      # child device 5 is installed in bay 3 in the fixtures: free it first
      ForemanDatacenter::DeviceBay.find(3).update!(installed_device_id: nil)
      bay = ForemanDatacenter::DeviceBay.find(2)
      assert_nil bay.installed_device_id

      bay.update!(installed_device_id: 5)

      assert_equal ForemanDatacenter::Device.find(5), bay.reload.installed_device
      assert_equal bay, ForemanDatacenter::Device.find(5).parent_device_bay
    end

    test 'only free child devices of the same rack are offered for a bay' do
      bay = ForemanDatacenter::DeviceBay.find(2)
      candidates = bay.available_child_devices.map(&:id)

      # device 6 is installed in bay 1 and device 5 in bay 3 (fixtures)
      assert_empty candidates

      ForemanDatacenter::DeviceBay.find(1).update!(installed_device_id: nil)
      assert_equal [6], bay.available_child_devices.map(&:id)
    end
  end
end
