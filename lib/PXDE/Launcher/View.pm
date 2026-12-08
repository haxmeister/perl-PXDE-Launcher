package PXDE::Launcher::View;
use v5.36;
use File::Basename qw(dirname);
use File::Spec;
use Encode qw(decode FB_CROAK);

sub document_path ($class) {
    my $dir = File::Spec->catdir(dirname(__FILE__), 'assets');
    if (defined(my $root = $ENV{PXDE_THEME_DIR})) {
        die "PXDE_THEME_DIR must be an absolute directory\n"
            unless File::Spec->file_name_is_absolute($root) && -d $root;
        my $override = File::Spec->catdir($root, 'launcher');
        $dir = $override if -e $override || -l $override;
    }
    for my $name (qw(launcher.rml launcher.rcss)) {
        my $path = File::Spec->catfile($dir, $name);
        die "Missing launcher theme file: $path\n" unless -f $path && -r _;
    }
    return File::Spec->rel2abs(File::Spec->catfile($dir, 'launcher.rml'));
}
sub _read_theme ($path) {
    die "Missing theme file: $path\n" unless -f $path;
    open my $fh, '<:raw', $path or die "Cannot open $path: $!\n";
    my $bytes = '';
    while (1) {
        my $n = read($fh, my $part, 65536);
        die "Cannot read $path: $!\n" unless defined $n;
        last unless $n;
        $bytes .= $part;
        die "Theme file exceeds 1 MiB: $path\n" if length($bytes) > 1048576;
    }
    close $fh or die "Cannot close $path: $!\n";
    return decode('UTF-8', $bytes, FB_CROAK);
}
sub _svg ($dir, $name) {
    die "SVG include must be a local .svg filename\n" unless $name =~ /\A[A-Za-z0-9_-][A-Za-z0-9_.-]*\.svg\z/;
    my $svg = _read_theme(File::Spec->catfile($dir, $name));
    $svg =~ s/\A\s*<\?xml[^?]*\?>\s*//;
    die "Invalid SVG include: $name\n" unless $svg =~ /\A\s*<svg\b[\s\S]*<\/svg>\s*\z/;
    return $svg;
}
sub document_source ($class, $path = undef) {
    $path //= $class->document_path;
    my $dir = dirname($path);
    my $rml = _read_theme($path);
    my $css = _read_theme(File::Spec->catfile($dir, 'launcher.rcss'));
    die "RCSS must not contain a closing style tag\n" if $css =~ m{</style}i;
    my $n = $rml =~ s{<link type="text/rcss" href="launcher\.rcss"\s*/>}{<style type="text/rcss">$css</style>}g;
    die "launcher.rml needs one launcher.rcss stylesheet link\n" unless $n == 1;
    $rml =~ s{<!-- PXDE_SVG ([^<>]+) -->}{_svg($dir, $1)}ge;
    return $rml;
}
sub escape ($text) {
    $text //= '';
    $text =~ s/&/&amp;/g;
    $text =~ s/</&lt;/g;
    $text =~ s/>/&gt;/g;
    $text =~ s/"/&quot;/g;
    $text =~ s/'/&#39;/g;
    $text =~ s/\{/&#123;/g;
    $text =~ s/\}/&#125;/g;
    return $text;
}
sub icon_markup ($class, $path = undef) {
    if (defined $path) {
        # The DOM expects Unicode, while Linux filenames may contain raw bytes.
        $path = eval { decode('UTF-8', $path, FB_CROAK) } unless utf8::is_utf8($path);
        if (defined $path && $path =~ m{\A/}) {
            my $tag = $path =~ /\.svg\z/i ? 'svg' : 'img';
            # RmlUi 6.3 treats one leading slash as its asset-root marker.
            # Add that marker before the actual absolute Linux filename.
            return '<' . $tag . ' class="icon" src="' . escape('/' . $path) . '"/>';
        }
    }
    return '<span class="icon fallback"></span>';
}
sub category_markup ($class, $categories, $active) {
    return join '', map {
        my $item = $categories->[$_];
        '<button id="category-' . $_ . '" class="category' .
            ($item->{id} eq $active ? ' selected' : '') . '">' .
            escape($item->{label}) . '</button>';
    } 0 .. $#$categories;
}
sub app_markup ($class, $launcher, $entries, $paths = undef) {
    return '<div class="empty">No matching applications.</div>' unless @$entries;
    $paths //= $launcher->can('icon_paths') ? $launcher->icon_paths($entries)
        : [map { scalar $launcher->icon_path($_) } @$entries];
    return join '', map {
        my $entry = $entries->[$_];
        '<button id="app-' . $_ . '" class="app' . ($_ == 0 ? ' selected' : '') .
            '" title="' . escape($entry->comment // $entry->name) . '">' .
            $class->icon_markup($paths->[$_]) .
            '<span class="name">' . escape($entry->name) . '</span></button>';
    } 0 .. $#$entries;
}
1;
