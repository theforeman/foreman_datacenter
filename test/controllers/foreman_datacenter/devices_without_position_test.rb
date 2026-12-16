require_relative '../../test_plugin_helper'

# Regression tests for crashes of 2.3.0 with devices that have no position in the rack (blades,
# PDUs, devices created through the API) and with saving racks.
module ForemanDatacenter
  class DevicesWithoutPositionTest < ActionController::TestCase
    tests ForemanDatacenter::DevicesController

    test 'a device without a position can be shown' do
      device = FactoryBot.create(:device)
      assert_nil device.position

      get :show, params: { id: device.id }, session: set_session_user

      assert_response :success
    end

    test 'a device without a position can be listed' do
      FactoryBot.create(:device)

      get :index, session: set_session_user

      assert_response :success
    end
  end

  class RackSaveTest < ActiveSupport::TestCase
    test 'a rack can be updated' do
      rack = ForemanDatacenter::Rack.first

      assert rack.update(name: 'renamed rack')
      assert_equal 'renamed rack', rack.reload.name
    end

    test 'a device without a position is valid' do
      device = FactoryBot.build(:device, position: nil)

      assert device.valid?, device.errors.full_messages.to_sentence
    end

    test 'a device whose position is already taken is refused' do
      rack = FactoryBot.create(:rack) # a new rack: the racks of the fixtures already hold devices
      first = FactoryBot.create(:device, position: 2, size: 1, side: :full, rack: rack)
      # a request loads the rack again; the grid of an already loaded rack is cached
      second = FactoryBot.build(:device, position: 2, size: 1, side: :full, rack: ForemanDatacenter::Rack.find(rack.id))

      refute second.valid?
      assert second.errors[:position].present?
    end
  end
end
