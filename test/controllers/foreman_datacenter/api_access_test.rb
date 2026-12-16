require_relative '../../test_plugin_helper'

# What users with and without the roles of the plugin may do through the REST API.
# (A service account that is not an admin needs the API permissions to use the plugin.)
module ForemanDatacenter
  class ApiSitesAccessTest < ActionController::TestCase
    tests ::Api::V2::ForemanDatacenter::SitesController

    def authenticate_as(user)
      User.current = nil # see ForemanDatacenterRoles#basic_auth_headers
      reset_api_credentials
      set_basic_auth(user, ForemanDatacenterRoles::PASSWORD)
    end

    test 'a manager can read, create, update and delete sites' do
      authenticate_as(datacenter_manager)

      get :index
      assert_response :success
      assert_equal ForemanDatacenter::Site.count, JSON.parse(@response.body)['total']

      post :create, params: { site: { name: 'api-role-site', facility: 'x' } }
      assert_response :created
      id = JSON.parse(@response.body)['id']

      put :update, params: { id: id, site: { facility: 'changed' } }
      assert_response :success
      assert_equal 'changed', ForemanDatacenter::Site.find(id).facility

      assert_difference 'ForemanDatacenter::Site.count', -1 do
        delete :destroy, params: { id: id }
      end
      assert_response :success
    end

    test 'an invalid site is refused with a validation error' do
      authenticate_as(datacenter_manager)

      assert_no_difference 'ForemanDatacenter::Site.count' do
        post :create, params: { site: { facility: 'no name' } }
      end
      assert_response :unprocessable_entity
    end

    test 'a viewer can read sites but not change them' do
      authenticate_as(datacenter_viewer)

      get :index
      assert_response :success
      assert_equal ForemanDatacenter::Site.count, JSON.parse(@response.body)['total']
      get :show, params: { id: ForemanDatacenter::Site.first.id }
      assert_response :success

      assert_no_difference 'ForemanDatacenter::Site.count' do
        post :create, params: { site: { name: 'forbidden' } }
        assert_response :forbidden
        delete :destroy, params: { id: ForemanDatacenter::Site.first.id }
        assert_response :forbidden
      end
      put :update, params: { id: ForemanDatacenter::Site.first.id, site: { facility: 'forbidden' } }
      assert_response :forbidden
    end

    test 'a user without a role of the plugin cannot use the API' do
      authenticate_as(user_without_datacenter_role)

      get :index
      assert_response :forbidden
      post :create, params: { site: { name: 'forbidden' } }
      assert_response :forbidden
    end

    test 'a missing site is a 404' do
      authenticate_as(datacenter_viewer)

      get :show, params: { id: 0 }
      assert_response :not_found
    end
  end

  class ApiAllResourcesAccessTest < ActionDispatch::IntegrationTest
    RESOURCES = %w[sites racks rack_groups device_roles manufacturers platforms device_types devices device_bays device_interfaces
                   device_interface_connections device_modules management_devices power_ports power_outlets console_ports
                   console_server_ports device_bay_templates interface_templates power_port_templates power_outlet_templates
                   console_port_templates console_server_port_templates].freeze

    def api_get(resource, user)
      get "/api/v2/foreman_datacenter/#{resource}", headers: basic_auth_headers(user)
    end

    test 'there is an API route for every resource' do
      RESOURCES.each do |resource|
        assert_includes Rails.application.routes.routes.map { |r| r.defaults[:controller] }, "api/v2/foreman_datacenter/#{resource}"
      end
    end

    test 'a viewer can list every resource' do
      viewer = datacenter_viewer

      RESOURCES.each do |resource|
        api_get(resource, viewer)
        assert_response :success, "#{resource}: expected success, got #{response.status}"
        assert JSON.parse(response.body).key?('results'), "#{resource}: no results key"
      end
    end

    test 'a viewer sees the same records as an admin' do
      viewer = datacenter_viewer
      admin = FactoryBot.create(:user, :admin)

      %w[sites racks devices device_types device_bays device_interfaces].each do |resource|
        api_get(resource, admin)
        admin_total = JSON.parse(response.body)['total']
        api_get(resource, viewer)
        assert_equal admin_total, JSON.parse(response.body)['total'], "#{resource}: a viewer must not get a shorter list than an admin"
        assert admin_total.positive?, "#{resource}: no data in the fixtures"
      end
    end

    test 'a user without a role of the plugin cannot list any resource' do
      user = user_without_datacenter_role

      RESOURCES.each do |resource|
        api_get(resource, user)
        assert_response :forbidden, "#{resource}: expected 403, got #{response.status}"
      end
    end

    test 'a viewer cannot write to any resource' do
      viewer = datacenter_viewer

      RESOURCES.each do |resource|
        # connections are created nested under an interface
        path = resource == 'device_interface_connections' ? 'device_interfaces/1/device_interface_connections' : resource
        post "/api/v2/foreman_datacenter/#{path}", headers: basic_auth_headers(viewer), params: '{}'
        assert_response :forbidden, "#{resource}: expected 403 on create, got #{response.status}"
      end
    end

    test 'the show of a device carries what is needed to place it in a rack' do
      get "/api/v2/foreman_datacenter/devices/#{ForemanDatacenter::Device.find(3).id}", headers: basic_auth_headers(datacenter_viewer)
      assert_response :success
      device = JSON.parse(response.body)

      %w[name position face side size rack site device_type device_role device_bays].each do |key|
        assert device.key?(key), "missing #{key}"
      end
      assert_equal ForemanDatacenter::Device.find(3).device_bays.count, device['device_bays'].size
    end

    test 'bays tell which device is installed in them' do
      get "/api/v2/foreman_datacenter/device_bays/1", headers: basic_auth_headers(datacenter_viewer)
      assert_response :success
      bay = JSON.parse(response.body)

      assert_equal 6, bay['installed_device_id']
      assert_equal 'Device6DT3_DR2_CHILD', bay['installed_device']['name']
      assert_equal 'Device3DT2_DR1_PARENT', bay['device']['name']
    end

    test 'an interface connection names both of its devices' do
      connection = ForemanDatacenter::DeviceInterfaceConnection.create!(interface_a: 4, interface_b: 8, connection_status: :connected)
      get "/api/v2/foreman_datacenter/device_interface_connections/#{connection.id}", headers: basic_auth_headers(datacenter_viewer)
      assert_response :success
      body = JSON.parse(response.body)

      assert_equal 'Device1DT1_DR1_NONE', body['first_interface']['device']['name']
      assert_equal 'Device2DT2_DR1_NONE', body['second_interface']['device']['name']
    end

    test 'the password of a management device is never returned' do
      ForemanDatacenter::ManagementDevice.any_instance.stubs(:encryption_key).returns('25d224dd383e92a7e0c82b8bf7c985e815f34cf5')
      manager = datacenter_manager

      post '/api/v2/foreman_datacenter/management_devices', headers: basic_auth_headers(manager),
           params: { management_device: { device_id: 2, console_url: 'https://c.example', login: 'root', password: 'Hunter2-secret' } }.to_json
      assert_response :created
      refute_includes response.body, 'Hunter2-secret'
      refute JSON.parse(response.body).key?('password')

      get '/api/v2/foreman_datacenter/management_devices', headers: basic_auth_headers(manager)
      refute_includes response.body, 'Hunter2-secret'
      refute_includes response.body, '"password"'
      assert_includes ForemanDatacenter::ManagementDevice.find_by!(device_id: 2).password_in_db, 'encrypted-'
    end
  end
end
