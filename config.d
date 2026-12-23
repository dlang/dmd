#!/usr/bin/env dub
/+
dub.sdl:
    name "config"
    targetPath "generated/dub-gen"
+/
/**
Generates the compiler version, the version printed with `dmd --version`.

Outputs a file with the generated version which is imported as a string literal
in the compiler source code.
*/
module config;

void main(const string[] args)
{
    import std.file : mkdirRecurse, readText;
    import std.path : buildPath;
    import std.string : strip;

    const outputDirectory = args[1];
    const versionFile = args[2];

    mkdirRecurse(outputDirectory);
    const version_ = versionFile.readText.strip;

    updateIfChanged(buildPath(outputDirectory, "VERSION"), version_);

    if (args.length > 3)
    {
        const sysConfigDirectory = args[3];
        const path = buildPath(outputDirectory, "SYSCONFDIR.imp");
        updateIfChanged(path, sysConfigDirectory);
    }
}

/**
Writes given the content to the given file.

The content will only be written to the file specified in `path` if that file
doesn't exist, or the content of the existing file is different from the given
content.

This makes sure the timestamp of the file is only updated when the
content has changed. This will avoid rebuilding when the content hasn't changed.

Params:
    path = the path to the file to write the content to
    content = the content to write to the file
*/
void updateIfChanged(const string path, const string content)
{
    import std.file : exists, readText, write;

    const existingContent = path.exists ? path.readText : "";

    if (content != existingContent)
        write(path, content);
}
