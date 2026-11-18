-- Minimum Java to run jdtls (1.63+: JavaSE-25)
local JDTLS_MIN_JAVA = 25

-- Files that make a folder a build project (LazyVim's root rules apply then)
local BUILD_FILES = { "pom.xml", "build.gradle", "build.gradle.kts", "build.xml" }

return {
  {
    "mfussenegger/nvim-jdtls",
    opts = function(_, opts)
      local jdks = require("util.jdks")
      -- fixed path, not default-java (21 on Debian 13) nor `sdk use`
      local jdk = jdks.for_target(JDTLS_MIN_JAVA)
      if jdk then
        table.insert(opts.cmd, "--java-executable=" .. jdk .. "/bin/java")
      else
        vim.notify(
          ("jdtls needs JDK %d+: sdk install java <%d+>-tem (or bootstrap, option 12)"):format(
            JDTLS_MIN_JAVA,
            JDTLS_MIN_JAVA
          ),
          vim.log.levels.WARN,
          { title = "jdtls" }
        )
      end
      -- Heap cap + GC that gives memory back (VS Code's defaults). jdtls.py
      -- only sets -Xms1G, so the JVM could grow to 1/4 of RAM (~9 GB here).
      vim.list_extend(opts.cmd, {
        "--jvm-arg=-Xmx2G",
        "--jvm-arg=-XX:+UseParallelGC",
        "--jvm-arg=-XX:GCTimeRatio=4",
        "--jvm-arg=-XX:AdaptiveSizePolicyWeight=90",
        "--jvm-arg=-Dsun.zip.disableMemoryMapping=true",
      })

      -- No build file ==> root from util/jdks.lua (.sdkmanrc/.git/folder),
      -- so plain projects also get their own workspace below.
      local build_root = opts.root_dir
      opts.root_dir = function(path)
        if vim.fs.root(path, BUILD_FILES) then
          return build_root(path)
        end
        return jdks.plain_root(path)
      end
      -- Workspace per path, not per folder name: two projects called `demo`
      -- shared one workspace and mixed their indexes.
      opts.project_name = function(root)
        return root and (vim.fs.basename(root) .. "-" .. vim.fn.sha256(root):sub(1, 8))
      end

      opts.settings.java = vim.tbl_deep_extend("force", opts.settings.java or {}, {
        -- re-import on pom.xml/build.gradle changes without asking
        configuration = { updateBuildConfiguration = "automatic" },
        -- goto definition into dependencies shows their real source
        eclipse = { downloadSources = true },
        maven = { downloadSources = true },
        -- static imports offered by completion (tests)
        completion = {
          favoriteStaticMembers = {
            "org.junit.jupiter.api.Assertions.*",
            "org.junit.jupiter.api.Assumptions.*",
            "org.junit.jupiter.api.DynamicTest.*",
            "org.junit.Assert.*",
            "org.mockito.Mockito.*",
            "org.mockito.ArgumentMatchers.*",
          },
        },
      })
      -- JDKs your projects are compiled against, per project: the default one
      -- is the project's JDK (.sdkmanrc or SDKMAN's current, see util/jdks.lua)
      opts.jdtls = function(config)
        config.settings = vim.deepcopy(config.settings)
        config.settings.java.configuration.runtimes = jdks.runtimes(config.root_dir)
        return config
      end
      -- debug: resolveJavaExecutable one at a time (see lua/util/jdtls_serial.lua)
      require("util.jdtls_serial").apply()
    end,
  },

  -- pom.xml: completion and validation (also formats)
  { "mason-org/mason.nvim", opts = { ensure_installed = { "lemminx" } } },
  { "neovim/nvim-lspconfig", opts = { servers = { lemminx = {} } } },

  -- file name on `public class |` (see lua/util/blink_java_class.lua)
  {
    "saghen/blink.cmp",
    opts = function(_, opts)
      table.insert(opts.sources.default, "java_class")
      opts.sources.providers = opts.sources.providers or {}
      opts.sources.providers.java_class = {
        name = "JavaClass",
        module = "util.blink_java_class",
        score_offset = 100,
      }
    end,
  },
}
