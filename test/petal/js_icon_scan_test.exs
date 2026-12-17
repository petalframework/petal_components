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

  # In a scanned file a name only counts as a whole, plain class token:
  # from md:hero-x, !hero-x, hero-x!, hero-x/50 or hero-x[...] Tailwind
  # makes a rule for that form only, and the hook's bare hero-x still has
  # none.
  @hero_bare ~r/(?<![A-Za-z0-9_:!-])hero-[a-z0-9]+(?:-[a-z0-9]+)*(?![A-Za-z0-9_\-\/!\[])/

  # A name the JS puts together at run time: a string that ends in hero-
  # or in a hero- name and is followed by + (whatever comes before it in
  # the string), or hero-${ in a template literal.
  @built_name ~r/(?<![A-Za-z0-9_:-])hero-[a-z0-9-]*["'`]\s*\+|hero-(?:[a-z0-9]+-)*\$\{/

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

  defp hero_names(text, regex \\ @hero),
    do: regex |> Regex.scan(text) |> List.flatten() |> Enum.uniq()

  test "every hero-* class the JS hooks use is in a file an app's Tailwind scan reads" do
    in_js = @js |> File.read!() |> hero_names()
    assert in_js != [], "found no hero-* class in #{@js}; has the hook file moved?"

    files = scanned_files()
    assert Enum.any?(files, &String.ends_with?(&1, "lib/petal_components/toast.ex"))
    refute Enum.any?(files, &String.contains?(&1, "/showcase/"))

    scanned =
      files
      |> Enum.flat_map(&(&1 |> File.read!() |> hero_names(@hero_bare)))
      |> MapSet.new()

    missing = Enum.reject(in_js, &MapSet.member?(scanned, &1))

    assert missing == [],
           """
           assets/js/petal_components.js uses #{Enum.join(missing, ", ")}, \
           but no .ex or .heex file the package ships (outside lib/petal_components/showcase/) \
           names it as a whole class with no variant in front. In a Phoenix 1.8 app, whose \
           Tailwind reads only those files, the icon renders as an empty box. Write the full \
           class name as one literal string in the .ex file of the component the hook belongs \
           to, as @kind_icons in lib/petal_components/toast.ex does.
           """
  end

  test "the JS hooks build no hero-* class name at run time" do
    built = Regex.scan(@built_name, File.read!(@js)) |> List.flatten()

    assert built == [],
           """
           assets/js/petal_components.js builds a hero-* class name at run time: \
           #{Enum.map_join(built, ", ", &inspect/1)}. Tailwind only makes a rule for a name it \
           finds written out whole, and the test above only checks whole names, so a built \
           name gets no rule, its icon is an empty box, and the scan test cannot notice. \
           Write each full name as one literal string in the JS (as iconFor does), and again \
           in the .ex file of the component the hook belongs to.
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
