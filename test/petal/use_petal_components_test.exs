defmodule PetalComponents.UsePetalComponentsTest do
  use ExUnit.Case, async: true

  @source Path.expand("../../lib/petal_components.ex", __DIR__)

  # Tools outside this repo read lib/petal_components.ex as text to learn what
  # `use PetalComponents` imports. Petal Pro 4.4 to 4.5 ship a test that does
  # it with this regex and this parsing, and that test runs in customers'
  # apps. So the shape of the block is something a release has to keep: when
  # it changed (an attribute list spliced into the macro), their suites
  # failed with a MatchError on the first line below.
  describe "the import block in the source" do
    test "reads as the module list, the way Petal Pro's test reads it" do
      source = File.read!(@source)

      assert [_, block] = Regex.run(~r/import PetalComponents\.\{(.+?)\}/s, source)

      read =
        block
        |> String.split(",")
        |> Enum.map(&String.trim/1)
        |> Enum.reject(&(&1 == ""))
        |> Enum.map(&Module.concat(PetalComponents, &1))

      assert read == PetalComponents.imported_modules()
      assert length(read) > 50
    end

    # The regex takes the first match, so a comment or a doc that spells the
    # same opening text above the block would be read in its place.
    test "is the only text of that shape in the file" do
      source = File.read!(@source)

      assert length(Regex.scan(~r/import PetalComponents\.\{/, source)) == 1
    end
  end

  describe "use PetalComponents" do
    test "imports exactly imported_modules/0 and aliases HeroiconsV1" do
      module = Module.concat(__MODULE__, "Probe")

      [{^module, _bin} | _] =
        Code.compile_string("""
        defmodule #{inspect(module)} do
          use PetalComponents
          def env, do: __ENV__
        end
        """)

      env = module.env()

      # Everything in scope besides Kernel: an import of any other module
      # added to `use` (a helper, say) would change every app's scope.
      imported =
        for {mod, _funs} <- env.functions ++ env.macros,
            mod != Kernel,
            into: MapSet.new(),
            do: mod

      assert imported == MapSet.new(PetalComponents.imported_modules())
      assert env.aliases == [{HeroiconsV1, PetalComponents.HeroiconsV1}]
    after
      :code.purge(Module.concat(__MODULE__, "Probe"))
      :code.delete(Module.concat(__MODULE__, "Probe"))
    end

    test "imported_modules/0 names modules that exist, once each" do
      modules = PetalComponents.imported_modules()

      assert modules == Enum.uniq(modules)

      for mod <- modules do
        assert Code.ensure_loaded?(mod), "#{inspect(mod)} is imported but does not exist"
      end
    end
  end
end
