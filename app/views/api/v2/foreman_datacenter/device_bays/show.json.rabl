object @device_bay

extends "api/v2/foreman_datacenter/device_bays/main"

# RABL names a child after the class of its object (both would be "device"), so the JSON
# key is given explicitly; otherwise the installed device overwrites the parent device.
child :device => :device do
  attributes :id, :name, :serial, :position, :face, :side, :size, :status, :primary_ip4, :primary_ip6
end

child :installed_device => :installed_device do
  attributes :id, :name, :serial, :position, :face, :side, :size, :status, :primary_ip4, :primary_ip6
end
