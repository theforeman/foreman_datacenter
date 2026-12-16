# The fixtures of this plugin live in test/fixtures/foreman_datacenter, outside of the fixture
# directory of Foreman core, so `fixtures :all` does not load them (Rails 7.0 supports a single
# fixture path). They are loaded here explicitly.
#
# This must happen in before_setup, i.e. before Rails opens the transaction of the test: like the
# core fixtures, the rows are then committed once and shared by all tests (Rails remembers that a
# fixture was loaded, so loading it inside a test transaction would leave later tests without it).
module ForemanDatacenterFixtures
  DIR = File.expand_path('fixtures/foreman_datacenter', __dir__)
  NAMES = Dir[File.join(DIR, '*.yml')].map { |file| File.basename(file, '.yml') }.sort.freeze

  # label => id of each fixture, read from the files (they all set an explicit id)
  IDS = NAMES.each_with_object({}) do |name, map|
    map[name] = (YAML.load_file(File.join(DIR, "#{name}.yml")) || {}).transform_values { |row| row['id'] }
  end

  # The accessors of Rails fixtures (sites(:one), racks(:one, :two), ...) for the plugin's fixtures
  NAMES.each do |name|
    define_method(name) do |*labels|
      model = "ForemanDatacenter::#{name.singularize.camelize}".constantize
      records = labels.map { |label| model.find(IDS.fetch(name).fetch(label.to_s)) }
      records.size == 1 ? records.first : records
    end
  end

  def before_setup
    load_datacenter_fixtures
    super
  end

  def load_datacenter_fixtures
    classes = NAMES.each_with_object({}) do |name, map|
      map[name] = "ForemanDatacenter::#{name.singularize.camelize}".constantize
    end
    ActiveRecord::FixtureSet.create_fixtures(DIR, NAMES, classes)
  end
end

# Users with the roles of the plugin, built from the permission registry of the plugin itself
# (Foreman does not write the roles of plugins to the database in the test environment).
module ForemanDatacenterRoles
  PASSWORD = 'password'.freeze # default of the :user factory

  def datacenter_registry
    Foreman::Plugin.find(:foreman_datacenter).rbac_registry
  end

  def datacenter_role(permission_names)
    datacenter_registry.setup_permissions!
    role = FactoryBot.create(:role)
    role.add_permissions!(permission_names.map(&:to_sym))
    role
  end

  def user_with(*roles)
    FactoryBot.create(:user, :with_mail, roles: [Role.default, *roles])
  end

  # the "Datacenter Manager" role of the plugin: everything
  def datacenter_manager
    user_with(datacenter_role(datacenter_registry.default_roles['Datacenter Manager']))
  end

  # like Foreman's built-in Viewer role, which receives every permission called view_*
  def datacenter_viewer
    view_permissions = datacenter_registry.permission_names.select { |name| name.to_s.start_with?('view_') }
    user_with(datacenter_role(view_permissions))
  end

  def user_without_datacenter_role
    user_with
  end

  # Core skips the authentication of API requests in the test environment while User.current is
  # set (its test setup makes that the admin): clear it, otherwise the first request of a test is
  # not made as the given user.
  def basic_auth_headers(user)
    User.current = nil
    {
      'Authorization' => ActionController::HttpAuthentication::Basic.encode_credentials(user.login, PASSWORD),
      'Accept' => 'application/json',
      'Content-Type' => 'application/json'
    }
  end
end

class ActiveSupport::TestCase
  fixtures :all
  include ForemanDatacenterFixtures
  include ForemanDatacenterRoles
end
