class SwitchSuperAdminEmailToJp < ActiveRecord::Migration[7.2]
  def up
    execute <<~SQL
      UPDATE users
      SET role = 'member'
      WHERE LOWER(TRIM(email)) = 'admin@lifehubs.com'
        AND role = 'super_admin'
    SQL

    execute <<~SQL
      UPDATE users
      SET role = 'super_admin'
      WHERE LOWER(TRIM(email)) = 'admin@lifehubs.jp'
    SQL
  end

  def down
    execute <<~SQL
      UPDATE users
      SET role = 'member'
      WHERE LOWER(TRIM(email)) = 'admin@lifehubs.jp'
        AND role = 'super_admin'
    SQL

    execute <<~SQL
      UPDATE users
      SET role = 'super_admin'
      WHERE LOWER(TRIM(email)) = 'admin@lifehubs.com'
    SQL
  end
end
