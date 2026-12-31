module Admin
  class UserPolicy < BasePolicy
    def update?
      super && (manageable? || record == user)
    end

    def destroy?
      super && manageable?
    end

    alias edit? update?

    private

    def manageable?
      super_admin? || !(record.has_cached_role?(:admin) || record.has_cached_role?(:super_admin))
    end
  end
end
