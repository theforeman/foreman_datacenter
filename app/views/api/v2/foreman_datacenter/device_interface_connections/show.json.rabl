object @device_interface_connection

extends "api/v2/foreman_datacenter/device_interface_connections/main"

# Explicit key names: RABL would otherwise name both children after their class
child :first_interface => :first_interface do
  attributes :id, :name, :mac_address, :ip_address
  child :device => :device do
    attributes :id, :name
  end
end

child :second_interface => :second_interface do
  attributes :id, :name, :mac_address, :ip_address
  child :device => :device do
    attributes :id, :name
  end
end
