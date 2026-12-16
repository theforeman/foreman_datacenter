# Passwords of management devices were stored in clear text by earlier versions of
# this plugin. Encrypt the existing ones with Foreman's encryption key, like the
# passwords of compute resources and HTTP proxies.
class EncryptManagementDevicePasswords < ActiveRecord::Migration[4.2]
  class Encryptor
    include EncryptValue

    def logger
      Rails.logger
    end
  end

  def up
    encryptor = Encryptor.new
    rows = stored_passwords
    return if rows.empty?

    if encryptor.encryption_key.blank?
      raise 'No Foreman encryption key found, refusing to leave management device passwords in clear text'
    end

    rows.each do |id, password|
      next unless encryptor.is_encryptable?(password)
      update_password(id, encryptor.encrypt_field(password))
    end
  end

  def down
    encryptor = Encryptor.new
    stored_passwords.each do |id, password|
      next unless encryptor.is_decryptable?(password)
      update_password(id, encryptor.decrypt_field(password))
    end
  end

  private

  def stored_passwords
    select_rows("SELECT id, password FROM management_devices WHERE password IS NOT NULL AND password <> ''")
  end

  def update_password(id, value)
    execute("UPDATE management_devices SET password = #{quote(value)} WHERE id = #{id.to_i}")
  end
end
