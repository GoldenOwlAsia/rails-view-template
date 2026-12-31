module Admin
  class UserPolicy < BasePolicy
    # A plain admin manages non-admin accounts and their own name. Only a
    # super_admin may touch another admin or a super_admin.
    def update?
      super && (manageable? || record == user)
    end

    def destroy?
      super && manageable?
    end

    alias edit? update?

    private

    # The user list asks this for every row. has_cached_role? reads the preloaded
    # roles, where admin? and super_admin? would each run a query.
    def manageable?
      super_admin? || !(record.has_cached_role?(:admin) || record.has_cached_role?(:super_admin))
    end
  end
end
