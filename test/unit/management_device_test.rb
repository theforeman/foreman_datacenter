require_relative '../test_plugin_helper'

module ForemanDatacenter
  class ManagementDeviceTest < ActiveSupport::TestCase
    # Device 2 has no management device in the fixtures
    def build_attributes(overrides = {})
      { device_id: 2, console_url: 'https://console.example', login: 'admin', password: 'Secret-123' }.merge(overrides)
    end

    setup do
      ForemanDatacenter::ManagementDevice.any_instance.stubs(:encryption_key).returns('25d224dd383e92a7e0c82b8bf7c985e815f34cf5')
    end

    test 'the password is stored encrypted and read back decrypted' do
      management_device = ForemanDatacenter::ManagementDevice.create!(build_attributes)

      stored = management_device.password_in_db
      assert stored.start_with?('encrypted-'), "expected an encrypted value, got #{stored.inspect}"
      refute_includes stored, 'Secret-123'
      assert_equal 'Secret-123', management_device.password
      assert_equal 'Secret-123', management_device.reload.password
    end

    test 'the clear text is not in the database column' do
      management_device = ForemanDatacenter::ManagementDevice.create!(build_attributes)

      raw = ForemanDatacenter::ManagementDevice.connection.select_value(
        "SELECT password FROM management_devices WHERE id = #{management_device.id}"
      )
      refute_includes raw, 'Secret-123'
    end

    test 'changing the password encrypts the new value' do
      management_device = ForemanDatacenter::ManagementDevice.create!(build_attributes)
      old_stored = management_device.password_in_db

      management_device.update!(password: 'Another-456')

      refute_equal old_stored, management_device.password_in_db
      assert management_device.password_in_db.start_with?('encrypted-')
      assert_equal 'Another-456', management_device.reload.password
    end

    test 'updating other attributes does not touch the stored password' do
      management_device = ForemanDatacenter::ManagementDevice.create!(build_attributes)
      old_stored = management_device.password_in_db

      management_device.update!(login: 'someone-else')

      assert_equal old_stored, management_device.reload.password_in_db
      assert_equal 'Secret-123', management_device.password
    end

    test 'the password is optional' do
      management_device = ForemanDatacenter::ManagementDevice.create!(build_attributes(password: nil))

      assert_nil management_device.reload.password
    end

    test 'a clear text password stored by an older version is still readable' do
      legacy = ForemanDatacenter::ManagementDevice.find(1)

      assert_equal 'pass', legacy.password_in_db
      assert_equal 'pass', legacy.password
    end

    test 'the console url is required' do
      management_device = ForemanDatacenter::ManagementDevice.new(build_attributes(console_url: nil))

      refute management_device.valid?
      assert management_device.errors[:console_url].present?
    end

    test 'to_label is the console url' do
      assert_equal 'ConsoleUrl_forDevice1_NONE', ForemanDatacenter::ManagementDevice.find(1).to_label
    end
  end
end
