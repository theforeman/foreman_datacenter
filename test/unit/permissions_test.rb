require_relative '../test_plugin_helper'

module ForemanDatacenter
  # These tests protect against the mistakes that made the plugin unusable for non-admin users:
  # actions that no permission grants, roles that miss a permission, permissions that are not
  # given to the built-in roles.
  class PermissionsTest < ActiveSupport::TestCase
    def plugin_actions
      Rails.application.routes.routes.map do |route|
        controller = route.defaults[:controller]
        action = route.defaults[:action]
        next unless controller && action
        next unless controller.start_with?('foreman_datacenter/', 'api/v2/foreman_datacenter/')

        "#{controller}/#{action}"
      end.compact.uniq.sort
    end

    test 'the plugin has user interface and API routes' do
      actions = plugin_actions

      assert actions.any? { |a| a.start_with?('foreman_datacenter/') }
      assert actions.any? { |a| a.start_with?('api/v2/foreman_datacenter/') }
    end

    test 'every routed action of the plugin is granted by a permission' do
      uncovered = plugin_actions.select { |action| Foreman::AccessControl.permissions_for_controller_action(action).empty? }

      assert_empty uncovered, "These actions are routed but no permission grants them, so only admins can use them:\n  #{uncovered.join("\n  ")}"
    end

    test 'importing a host into a device is granted by a permission' do
      assert Foreman::AccessControl.permissions_for_controller_action('hosts/import_to_device').any?
    end

    test 'the Datacenter Manager role has every permission of the plugin' do
      registry = datacenter_registry
      manager = registry.default_roles['Datacenter Manager'].map(&:to_sym)
      all = registry.permission_names.map(&:to_sym)

      assert_empty all - manager, 'permissions missing from the Datacenter Manager role'
      assert_empty manager - all, 'the Datacenter Manager role lists permissions that do not exist'
    end

    test 'the view permissions are handed to the built-in roles such as Viewer' do
      assert datacenter_registry.add_all_permissions_to_default_roles
    end

    test 'every resource that can be listed has a view permission for its model' do
      view_permissions = datacenter_registry.permission_names.map(&:to_s).select { |name| name.start_with?('view_') }

      # the record lookup of a controller is scoped by view_<controller name>
      controllers = plugin_actions.select { |a| a.end_with?('/index') }.map { |a| a.split('/')[-2] }.uniq
      missing = controllers.reject { |controller| view_permissions.include?("view_#{controller}") }

      assert_empty missing, "no view_<resource> permission for: #{missing.join(', ')}"
    end

    test 'the permissions point at models of the plugin' do
      datacenter_registry.registered_permissions.each do |name, options|
        resource_type = options[:resource_type]
        next if resource_type.blank?

        assert resource_type.safe_constantize, "#{name}: unknown resource type #{resource_type}"
      end
    end

    test 'a viewer can see but not change anything' do
      viewer = datacenter_viewer
      plugin_permissions = datacenter_registry.permission_names.map(&:to_s)
      names = viewer.roles.flat_map { |role| role.permissions.pluck(:name) } & plugin_permissions

      assert_includes names, 'view_sites'
      assert_includes names, 'view_devices'
      assert_equal [], names.reject { |name| name.start_with?('view_') }
    end
  end
end
