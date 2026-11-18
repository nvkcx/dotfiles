-- F5 on a Maven project without Maven ==> jdtls already compiles on every
-- save (into target/classes, like m2e in Eclipse), so running only needs the
-- classpath it knows: `java -cp` starts in ~0.05 s where `mvn compile
-- exec:java` takes ~1.2 s, almost all of it Maven's own JVM starting. Same
-- idea as VS Code's Run. The program also gets its own process instead of
-- living inside Maven's (exec:java). Used by util/runner.lua.
--
-- Anything off (no jdtls for the project, compile errors, no answer) ==> nil,
-- and the runner falls back to Maven, which also prints javac's errors.
local M = {}

-- jdtls still importing the project can take a while; past this, Maven runs
local TIMEOUT_MS = 10000

-- BuildWorkspaceStatus of java/buildWorkspace
local SUCCEEDED, WITH_ERROR = 1, 2

-- jdtls client whose root holds `root` (its root can be higher: .git, mvnw)
local function client_for(root)
  for _, c in ipairs(vim.lsp.get_clients({ name = "jdtls" })) do
    local r = c.config.root_dir
    if r and (root == r or vim.startswith(root, r .. "/")) then
      return c
    end
  end
end

-- Command to run `o.main` of the Maven project at `o.root` with the classpath
-- jdtls resolves ==> done(cmd) or done(nil, why, quiet). o = { root, main,
-- args (" a b" or ""), prefix (JAVA_HOME export or "") }.
function M.maven_cmd(o, done)
  local client = client_for(o.root)
  if not client then
    return done(nil, "jdtls is not running", true)
  end
  local finished = false
  local function finish(cmd, why, quiet)
    if not finished then
      finished = true
      vim.schedule(function()
        done(cmd, why, quiet)
      end)
    end
  end
  vim.defer_fn(function()
    finish(nil, "jdtls did not answer in time (still importing?)")
  end, TIMEOUT_MS)

  -- Incremental build: waits for the autobuild of the last save to finish
  client:request("java/buildWorkspace", false, function(err, status)
    if err or status ~= SUCCEEDED then
      return finish(nil, err and err.message or "build status " .. tostring(status), status == WITH_ERROR)
    end
    -- "" = the project holding the main class (java-debug looks it up)
    local params = { command = "vscode.java.resolveClasspath", arguments = { o.main, "" } }
    client:request("workspace/executeCommand", params, function(err2, paths)
      if err2 or type(paths) ~= "table" then
        return finish(nil, err2 and err2.message or "no classpath")
      end
      local function existing(list)
        return vim.tbl_filter(function(p)
          return vim.uv.fs_stat(p) ~= nil
        end, list or {})
      end
      local mp, cp = existing(paths[1]), existing(paths[2])
      if #cp == 0 and #mp == 0 then
        return finish(nil, "empty classpath")
      end
      local sh = vim.fn.shellescape
      finish(
        string.format(
          "%scd %s && java%s%s %s%s",
          o.prefix,
          sh(o.root),
          #mp > 0 and (" -p " .. sh(table.concat(mp, ":"))) or "",
          #cp > 0 and (" -cp " .. sh(table.concat(cp, ":"))) or "",
          sh(o.main),
          o.args
        )
      )
    end)
  end)
end

return M
