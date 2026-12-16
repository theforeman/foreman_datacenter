require_relative '../test_plugin_helper'

module ForemanDatacenter
  class RackTest < ActiveSupport::TestCase
    PARENT_TYPE = 2 # a parent: devices of this type get bays from the templates
    CHILD_TYPE = 3

    def new_device(rack, name, overrides = {})
      ForemanDatacenter::Device.create!({ name: name, device_type_id: 1, device_role_id: 1, rack_id: rack.id }.merge(overrides))
    end

    setup do
      @rack = FactoryBot.create(:rack)
    end

    test 'a device without a position is unpositioned' do
      loose = new_device(@rack, 'loose-device')

      assert_includes @rack.unpositioned_devices, loose
    end

    test 'a device with a position is not unpositioned' do
      placed = new_device(@rack, 'placed-device', position: 2, size: 1, side: :full)

      refute_includes @rack.unpositioned_devices, placed
    end

    test 'a device installed in the bay of a parent is not unpositioned' do
      chassis = new_device(@rack, 'chassis', device_type_id: PARENT_TYPE, position: 2, size: 2, side: :full)
      blade = new_device(@rack, 'blade', device_type_id: CHILD_TYPE)
      chassis.device_bays.first.update!(installed_device_id: blade.id)

      refute_includes @rack.reload.unpositioned_devices, blade
    end

    test 'a child device that is not installed anywhere is still unpositioned' do
      blade = new_device(@rack, 'blade-on-the-shelf', device_type_id: CHILD_TYPE)

      assert_includes @rack.unpositioned_devices, blade
    end

    test 'taking a device out of its bay makes it unpositioned again' do
      chassis = new_device(@rack, 'chassis', device_type_id: PARENT_TYPE, position: 2, size: 2, side: :full)
      blade = new_device(@rack, 'blade', device_type_id: CHILD_TYPE)
      bay = chassis.device_bays.first
      bay.update!(installed_device_id: blade.id)
      refute_includes @rack.unpositioned_devices, blade

      bay.update!(installed_device_id: nil)

      assert_includes @rack.unpositioned_devices, blade
    end

    test 'devices of other racks are not mixed in' do
      other = FactoryBot.create(:rack)
      stray = new_device(other, 'stray')

      refute_includes @rack.unpositioned_devices, stray
    end
  end
end
