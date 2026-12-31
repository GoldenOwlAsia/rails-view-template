class UserParams
  class << self
    def permitted_attributes
      updatable_attributes + [
        :email,
        :password,
        :password_confirmation
      ]
    end

    # Email and password are set once, on create. After that the account's owner
    # can reset the password through Devise; nothing in the app changes the email.
    def updatable_attributes
      [
        :first_name,
        :last_name
      ]
    end
  end
end
