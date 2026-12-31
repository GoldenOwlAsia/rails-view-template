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

    def manageable?
      super_admin? || !(record.admin? || record.super_admin?)
    end
  end
end
