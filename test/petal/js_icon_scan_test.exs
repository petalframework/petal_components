defmodule PetalComponents.JsIconScanTest do
  use ExUnit.Case, async: true

  # The hooks in assets/js/petal_components.js put hero-* classes on spans
  # they build at run time. In a Phoenix 1.8 app, app.css starts with
  # `@import "tailwindcss" source(none)` and the documented install adds
  # `@source "../../deps/petal_components/**/*.*ex"` (minus the showcase
  # folder), so Tailwind reads only this package's Elixir and HEEx files,
  # never the JS. A hero-* name that appears only in the JS gets no rule
  # from the heroicons plugin, and the icon is an empty box. The toast's
  # four kind icons shipped that way up to 4.19.0. Apps without
  # source(none), such as Petal Pro and petal.build, never show it, so
  # only this test and scripts/install_smoke.sh catch it.

  @app_root Path.expand("../..", __DIR__)
  @js Path.join(@app_root, "assets/js/petal_components.js")
  @hero ~r/(?<![A-Za-z0-9_-])hero-[a-z0-9]+(?:-[a-z0-9]+)*(?![A-Za-z0-9_-])/

  # Every .ex, .heex, .eex and .leex file in the paths the Hex package
  # ships, outside the showcase folder the install leaves out of the scan.
  defp scanned_files do
    for path <- Mix.Project.config()[:package][:files],
        full = Path.join(@app_root, path),
        file <-
          if(File.dir?(full),
            do: Path.wildcard(Path.join(full, "**/*.{ex,heex,eex,leex}")),
            else: [full]
          ),
        Path.extname(file) in ~w(.ex .heex .eex .leex),
        not String.contains?(file, "/lib/petal_components/showcase/"),
        do: file
  end

  defp hero_names(text), do: @hero |> Regex.scan(text) |> List.flatten() |> Enum.uniq()

  test "every hero-* class the JS hooks use is in a file an app's Tailwind scan reads" do
    in_js = @js |> File.read!() |> hero_names()
    assert in_js != [], "found no hero-* class in #{@js}; has the hook file moved?"

    files = scanned_files()
    assert Enum.any?(files, &String.ends_with?(&1, "lib/petal_components/toast.ex"))
    refute Enum.any?(files, &String.contains?(&1, "/showcase/"))

    scanned = files |> Enum.flat_map(&(&1 |> File.read!() |> hero_names())) |> MapSet.new()
    missing = Enum.reject(in_js, &MapSet.member?(scanned, &1))

    assert missing == [],
           """
           assets/js/petal_components.js uses #{Enum.join(missing, ", ")}, \
           but no .ex or .heex file the package ships (outside lib/petal_components/showcase/) \
           names it. In a Phoenix 1.8 app, whose Tailwind reads only those files, the icon \
           renders as an empty box. Write the full class name, as one literal string, in the \
           component's .ex file next to the hook it belongs to (see @kind_icons in \
           lib/petal_components/toast.ex), and add it to the check in scripts/install_smoke.sh.
           """
  end

  test "toast.ex lists the same four icons as the hook's iconFor" do
    js = File.read!(@js)

    [icon_for] =
      Regex.run(~r/\n  iconFor\(kind\) \{\n.*?\n  \},\n/s, js) ||
        flunk("could not find iconFor(kind) in #{@js}")

    hook = hero_names(icon_for)

    assert length(hook) == 4

    assert Enum.sort(PetalComponents.Toast.__kind_icons__()) == Enum.sort(hook),
           "the toast hook's iconFor map and @kind_icons in lib/petal_components/toast.ex " <>
             "have drifted apart: hook #{inspect(hook)}, toast.ex " <>
             "#{inspect(PetalComponents.Toast.__kind_icons__())}. Change both together."
  end
end
