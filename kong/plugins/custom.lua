-- kong/plugins/custom.lua
-- Custom Lua logic loaded via Kong pre-function (serverless) plugin.
--
-- Behavior: Injects a response header  X-Platform: kong-secure-api
-- on every proxied request.  This demonstrates version-controlled
-- Lua logic deployed through a ConfigMap and referenced in the
-- Kong declarative configuration.
--
-- In the Helm chart this file is mounted as a ConfigMap and the
-- pre-function plugin references its contents in kong.yaml.

-- The code below is the standalone function body used by pre-function:
kong.response.set_header("X-Platform", "kong-secure-api")
