defmodule Hexpds.AuthTest do
  use ExUnit.Case

  alias Hexpds.Auth

  setup do
    original_password = Application.get_env(:hexpds, :admin_password)
    Application.put_env(:hexpds, :admin_password, "supersecret")

    on_exit(fn ->
      Application.put_env(:hexpds, :admin_password, original_password)
    end)

    :ok
  end

  describe "admin_auth/1" do
    test "returns true for correct admin credentials" do
      credentials = Base.encode64("admin:supersecret")
      assert Auth.admin_auth("Basic " <> credentials) == true
    end

    test "returns false for incorrect admin password" do
      credentials = Base.encode64("admin:wrongpassword")
      assert Auth.admin_auth("Basic " <> credentials) == false
    end

    test "returns false for incorrect username" do
      credentials = Base.encode64("notadmin:supersecret")
      assert Auth.admin_auth("Basic " <> credentials) == false
    end

    test "returns false for malformed basic auth header" do
      assert Auth.admin_auth("Bearer somesupersecrettoken") == false
    end

    test "returns false for incorrectly formatted credentials" do
      credentials = Base.encode64("adminsupersecret")
      assert Auth.admin_auth("Basic " <> credentials) == false
    end
  end
end
