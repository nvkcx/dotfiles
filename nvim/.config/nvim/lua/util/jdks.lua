-- Installed JDKs (SDKMAN and Debian) and which JDK a project asks for. Used by
-- plugins/java.lua (jdtls runtimes) and util/runner.lua (rr/ra), so the
-- editor and F5 compile with the same JDK.
local M = {}

local SDK_JAVA = vim.fn.expand("~") .. "/.sdkman/candidates/java"

-- Major version of a JDK folder (8, 17, 25...) ==> from its `release` file
local function major_of(real)
  local ok, lines = pcall(vim.fn.readfile, real .. "/release")
  local v = ok and table.concat(lines, "\n"):match('JAVA_VERSION="([^"]+)"')
  return v and tonumber(v:match("^1%.(%d+)") or v:match("^(%d+)"))
end

-- Major => path of each JDK with javac. Symlinks are resolved to avoid
-- duplicates (current, default-java, java-1.25.0-...). SDKMAN goes first, so
-- if the same major version is in both places, SDKMAN's wins.
local function installed()
  local roots = {
    SDK_JAVA .. "/*",
    "/usr/lib/jvm/*",
  }
  local by_major, seen = {}, {}
  for _, glob in ipairs(roots) do
    for _, dir in ipairs(vim.fn.glob(glob, false, true)) do
      local real = vim.uv.fs_realpath(dir)
      -- requires javac: a bare JRE can't compile
      if real and not seen[real] and vim.fn.executable(real .. "/bin/javac") == 1 then
        seen[real] = true
        local major = major_of(real)
        major = major and tostring(major)
        if major and not by_major[major] then
          by_major[major] = real
        end
      end
    end
  end
  return by_major
end

-- Runtimes in the format jdtls expects (java.configuration.runtimes)
function M.discover()
  local runtimes = {}
  for major, path in pairs(installed()) do
    local name = major == "8" and "JavaSE-1.8" or ("JavaSE-" .. major)
    table.insert(runtimes, { name = name, path = path })
  end
  table.sort(runtimes, function(a, b)
    return a.name < b.name
  end)
  return runtimes
end

-- "1.8" | "8" | "17" ==> 8 | 8 | 17
local function to_major(v)
  return tonumber(v:match("^1%.(%d+)") or v:match("^(%d+)"))
end

-- First what pins the compiler level, then what suggests it.
-- Gradle: best effort, not tested against a real project.
local patterns = {
  maven = {
    "<maven%.compiler%.release>%s*([%d%.]+)%s*<",
    "<release>%s*([%d%.]+)%s*</release>",
    "<maven%.compiler%.target>%s*([%d%.]+)%s*<",
    "<maven%.compiler%.source>%s*([%d%.]+)%s*<",
    "<java%.version>%s*([%d%.]+)%s*<",
    "<target>%s*([%d%.]+)%s*</target>",
    "<source>%s*([%d%.]+)%s*</source>",
  },
  gradle = {
    "JavaLanguageVersion%.of%(%s*(%d+)%s*%)",
    "jvmToolchain%(%s*(%d+)%s*%)",
    "JavaVersion%.VERSION_(1_%d+)",
    "JavaVersion%.VERSION_(%d+)",
    "sourceCompatibility%s*=%s*['\"]([%d%.]+)['\"]",
  },
}

-- Java version the project asks for ==> number or nil. If the module doesn't
-- pin it, it follows up to the parent pom/gradle, only while one exists in the
-- folder above.
function M.target_release(p_type, root)
  local files = p_type == "maven" and { "pom.xml" } or { "build.gradle", "build.gradle.kts" }
  local function has_build(dir)
    for _, f in ipairs(files) do
      if vim.fn.filereadable(dir .. "/" .. f) == 1 then
        return dir .. "/" .. f
      end
    end
  end

  local dir = root
  for _ = 1, 4 do
    local path = has_build(dir)
    if not path then
      return nil
    end
    local content = table.concat(vim.fn.readfile(path), "\n")
    for _, pat in ipairs(patterns[p_type] or {}) do
      local v = content:match(pat)
      if v then
        return to_major(v:gsub("_", "."))
      end
    end
    local parent = vim.fn.fnamemodify(dir, ":h")
    if parent == dir then
      return nil
    end
    dir = parent
  end
end

-- Installed JDK for a Java level ==> path, major. The exact one if it exists;
-- otherwise the smallest one above it (a 17 runs fine on a 25). nil if none.
function M.for_target(major)
  local best_major, best_path
  for m, path in pairs(installed()) do
    m = tonumber(m)
    if m >= major and (not best_major or m < best_major) then
      best_major, best_path = m, path
    end
  end
  return best_path, best_major
end

-- JDK of a project whose build doesn't pin one (plain Java, or a pom without
-- a release) ==> path, major. The `.sdkmanrc` above `dir` (java=ID, SDKMAN's
-- per-project pin), else SDKMAN's `current`; nil if neither (then the
-- terminal's `java`). Before this, jdtls checked plain files against the JDK
-- it runs on (25) while F5 ran the terminal's (17): code that only compiles
-- on 21+ showed no error and failed on F5.
local warned = {}
function M.project_jdk(dir)
  local rc = vim.fs.root(dir, ".sdkmanrc")
  local id
  for _, line in ipairs(rc and vim.fn.readfile(rc .. "/.sdkmanrc") or {}) do
    id = id or line:match("^%s*java%s*=%s*(%S+)")
  end
  if id then
    local real = vim.uv.fs_realpath(SDK_JAVA .. "/" .. id)
    if real and vim.fn.executable(real .. "/bin/java") == 1 then
      return real, major_of(real)
    end
    if not warned[id] then
      warned[id] = true
      vim.notify(
        ("%s/.sdkmanrc asks for java %s, not installed: sdk install java %s"):format(rc, id, id),
        vim.log.levels.WARN,
        { title = "Java" }
      )
    end
  end
  local current = vim.uv.fs_realpath(SDK_JAVA .. "/current")
  if current then
    return current, major_of(current)
  end
end

-- jdtls root of a project with no build file ==> the nearest folder with a
-- `.sdkmanrc` or `.git`, else the file's folder. Without it nvim-jdtls fell
-- back to the cwd and jdtls.py named the workspace after the cwd's basename.
function M.plain_root(file)
  return vim.fs.root(file, { ".sdkmanrc", ".git" }) or vim.fs.dirname(file)
end

-- Runtimes for the jdtls of `root` ==> discover() with the project's JDK
-- (project_jdk) as the default: that is the level jdtls checks plain files
-- against, and the JDK F5 runs them with.
function M.runtimes(root)
  local list = M.discover()
  local path, major = M.project_jdk(root)
  if not (path and major) then
    return list
  end
  local name = major == 8 and "JavaSE-1.8" or ("JavaSE-" .. major)
  for _, r in ipairs(list) do
    if r.name == name then
      r.path, r.default = path, true
      return list
    end
  end
  table.insert(list, { name = name, path = path, default = true })
  return list
end

return M
