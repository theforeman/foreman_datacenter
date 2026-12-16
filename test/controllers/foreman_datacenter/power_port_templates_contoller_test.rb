require_relative '../../test_plugin_helper'

module ForemanDatacenter
  # Power port templates only exist nested under a device type:
  # /datacenter/device_types/:device_type_id/power_ports
  class PowerPortTemplatesControllerTest < ActionController::TestCase
    describe ForemanDatacenter::PowerPortTemplatesController do
      setup do
        @template = ForemanDatacenter::PowerPortTemplate.first
        @device_type_id = @template.device_type_id
      end

      def test_new
        get :new, params: { device_type_id: @device_type_id }, session: set_session_user
        assert_response :success
        assert_select 'form input[type=submit]'
      end

      def test_new_for_unknown_device_type
        get :new, params: { device_type_id: 0 }, session: set_session_user
        assert_response :not_found
      end

      def test_create_invalid
        assert_no_difference 'ForemanDatacenter::PowerPortTemplate.count' do
          post :create, params: { device_type_id: @device_type_id, power_port_template: { name: nil } }, session: set_session_user
        end
        assert_template 'new'
      end

      def test_create_valid
        assert_difference 'ForemanDatacenter::PowerPortTemplate.count', 1 do
          post :create, params: { device_type_id: @device_type_id, power_port_template: { name: 'PSU9' } }, session: set_session_user
        end
        assert_redirected_to device_type_url(@device_type_id)
        assert_equal 'PSU9', ForemanDatacenter::PowerPortTemplate.order(:id).last.name
      end

      def test_destroy
        assert_difference 'ForemanDatacenter::PowerPortTemplate.count', -1 do
          delete :destroy, params: { device_type_id: @device_type_id, id: @template.id }, session: set_session_user
        end
        assert_redirected_to device_type_url(@device_type_id)
      end

      def test_users_without_permission_are_denied
        users(:one).roles = [Role.default]
        post :create, params: { device_type_id: @device_type_id, power_port_template: { name: 'PSU9' } },
                      session: { user: users(:one).id, expires_at: 5.minutes.from_now }
        assert_response :forbidden
      end
    end
  end
end
