require_relative '../../test_plugin_helper'

# What users with and without the roles of the plugin may do in the web interface.
module ForemanDatacenter
  class SitesRoleAccessTest < ActionController::TestCase
    tests ForemanDatacenter::SitesController

    def as(user)
      { user: user.id, expires_at: 5.minutes.from_now }
    end

    test 'a manager can list, show, create, update and delete sites' do
      manager = datacenter_manager

      get :index, session: as(manager)
      assert_response :success

      get :show, params: { id: ForemanDatacenter::Site.first.id }, session: as(manager)
      assert_response :success

      assert_difference 'ForemanDatacenter::Site.count', 1 do
        post :create, params: { site: { name: 'role-test-site' } }, session: as(manager)
      end
      assert_redirected_to sites_url

      site = ForemanDatacenter::Site.find_by!(name: 'role-test-site')
      put :update, params: { id: site.id, site: { facility: 'changed' } }, session: as(manager)
      assert_equal 'changed', site.reload.facility

      assert_difference 'ForemanDatacenter::Site.count', -1 do
        delete :destroy, params: { id: site.id }, session: as(manager)
      end
    end

    test 'a viewer can list and show sites' do
      viewer = datacenter_viewer

      get :index, session: as(viewer)
      assert_response :success
      get :show, params: { id: ForemanDatacenter::Site.first.id }, session: as(viewer)
      assert_response :success
    end

    test 'a viewer gets the search suggestions and the help page' do
      viewer = datacenter_viewer

      get :auto_complete_search, params: { search: 's' }, session: as(viewer)
      assert_response :success
      get :welcome, session: as(viewer)
      assert_response :success
    end

    test 'a viewer cannot change sites' do
      viewer = datacenter_viewer
      site = ForemanDatacenter::Site.first

      get :new, session: as(viewer)
      assert_response :forbidden
      get :edit, params: { id: site.id }, session: as(viewer)
      assert_response :forbidden

      assert_no_difference 'ForemanDatacenter::Site.count' do
        post :create, params: { site: { name: 'forbidden-site' } }, session: as(viewer)
        assert_response :forbidden
        delete :destroy, params: { id: site.id }, session: as(viewer)
        assert_response :forbidden
      end
      put :update, params: { id: site.id, site: { facility: 'forbidden' } }, session: as(viewer)
      assert_response :forbidden
      refute_equal 'forbidden', site.reload.facility
    end

    test 'a viewer cannot reach the move page' do
      get :move, params: { id: ForemanDatacenter::Site.first.id }, session: as(datacenter_viewer)
      assert_response :forbidden
    end

    test 'a manager can reach the move page of a site that has racks' do
      get :move, params: { id: ForemanDatacenter::Site.find(1).id }, session: as(datacenter_manager)
      assert_response :success
    end

    test 'a user without a role of the plugin is denied everywhere' do
      user = user_without_datacenter_role

      get :index, session: as(user)
      assert_response :forbidden
      get :show, params: { id: ForemanDatacenter::Site.first.id }, session: as(user)
      assert_response :forbidden
      assert_no_difference 'ForemanDatacenter::Site.count' do
        post :create, params: { site: { name: 'forbidden-site' } }, session: as(user)
      end
      assert_response :forbidden
    end
  end

  class PowerPortsRoleAccessTest < ActionController::TestCase
    tests ForemanDatacenter::PowerPortsController

    def as(user)
      { user: user.id, expires_at: 5.minutes.from_now }
    end

    # power port 1 is connected to outlet 1; outlet 2 is not used by this port
    test 'a manager can connect, plan and disconnect a power port' do
      manager = datacenter_manager
      port = ForemanDatacenter::PowerPort.find(1)

      get :new_connection, params: { id: port.id }, session: as(manager)
      assert_response :success

      patch :connect, params: { id: port.id, power_outlet: { id: 2 }, power_port: { connection_status: 'planned' } }, session: as(manager)
      assert_equal 2, port.reload.power_outlet_id
      assert port.planned?

      patch :disconnect, params: { id: port.id }, session: as(manager)
      assert_nil port.reload.power_outlet_id
    end

    test 'a viewer cannot connect a power port' do
      viewer = datacenter_viewer
      port = ForemanDatacenter::PowerPort.find(1)

      patch :connect, params: { id: port.id, power_outlet: { id: 2 }, power_port: { connection_status: 'planned' } }, session: as(viewer)

      assert_response :forbidden
      assert_equal 1, port.reload.power_outlet_id
    end
  end

  class ConsolePortsRoleAccessTest < ActionController::TestCase
    tests ForemanDatacenter::ConsolePortsController

    def as(user)
      { user: user.id, expires_at: 5.minutes.from_now }
    end

    # console ports had no connection permission at all, so only admins could connect them
    test 'a manager can open the connection page of a console port' do
      get :new_connection, params: { id: ForemanDatacenter::ConsolePort.first.id }, session: as(datacenter_manager)

      assert_response :success
    end

    test 'a viewer cannot open the connection page of a console port' do
      get :new_connection, params: { id: ForemanDatacenter::ConsolePort.first.id }, session: as(datacenter_viewer)

      assert_response :forbidden
    end
  end

  class DeviceBaysRoleAccessTest < ActionController::TestCase
    tests ForemanDatacenter::DeviceBaysController

    def as(user)
      { user: user.id, expires_at: 5.minutes.from_now }
    end

    # bay 1 of device 3 holds child device 6; bay 3 of device 4 holds child device 5
    test 'a manager can depopulate and populate a bay' do
      manager = datacenter_manager
      bay = ForemanDatacenter::DeviceBay.find(1)

      delete :depopulate, params: { id: bay.id }, session: as(manager)
      assert_nil bay.reload.installed_device_id

      patch :populate, params: { id: bay.id, device_bay: { installed_device_id: 6 } }, session: as(manager)
      assert_equal 6, bay.reload.installed_device_id
    end

    test 'a viewer cannot change what is installed in a bay' do
      viewer = datacenter_viewer
      bay = ForemanDatacenter::DeviceBay.find(1)

      delete :depopulate, params: { id: bay.id }, session: as(viewer)

      assert_response :forbidden
      assert_equal 6, bay.reload.installed_device_id
    end
  end

  class InterfaceConnectionsRoleAccessTest < ActionController::TestCase
    tests ForemanDatacenter::DeviceInterfaceConnectionsController

    def as(user)
      { user: user.id, expires_at: 5.minutes.from_now }
    end

    # the permission that grants destroy is called edit_device_interface_connections
    test 'a manager can delete a connection' do
      assert_difference 'ForemanDatacenter::DeviceInterfaceConnection.count', -1 do
        delete :destroy, params: { id: ForemanDatacenter::DeviceInterfaceConnection.first.id }, session: as(datacenter_manager)
      end
      assert_response :success
    end

    test 'a viewer cannot delete a connection' do
      assert_no_difference 'ForemanDatacenter::DeviceInterfaceConnection.count' do
        delete :destroy, params: { id: ForemanDatacenter::DeviceInterfaceConnection.first.id }, session: as(datacenter_viewer)
      end
      assert_response :forbidden
    end
  end
end
