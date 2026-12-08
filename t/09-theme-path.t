use v5.36;
use Test::More;
use File::Temp qw(tempdir);
use File::Spec;
use PXDE::Launcher::View;
local $ENV{PXDE_THEME_DIR};
delete $ENV{PXDE_THEME_DIR};
my $default = PXDE::Launcher::View->document_path;
ok -f $default, 'bundled launcher document';
my $root = tempdir(CLEANUP => 1);
$ENV{PXDE_THEME_DIR} = $root;
is PXDE::Launcher::View->document_path, $default, 'missing component falls back';
my $dir = File::Spec->catdir($root, 'launcher');
mkdir $dir or die $!;
eval { PXDE::Launcher::View->document_path };
like $@, qr/Missing launcher theme file/, 'incomplete component rejected';
for my $name (qw(launcher.rml launcher.rcss)) {
    open my $fh, '>', File::Spec->catfile($dir, $name) or die $!;
    print {$fh} 'test';
    close $fh;
}
is PXDE::Launcher::View->document_path, File::Spec->catfile($dir,'launcher.rml'), 'shared override selected';
$ENV{PXDE_THEME_DIR} = 'relative';
eval { PXDE::Launcher::View->document_path };
like $@, qr/absolute directory/, 'relative root rejected';
$ENV{PXDE_THEME_DIR} = $root;
sub put ($name, $text) {
    open my $fh, '>', File::Spec->catfile($dir, $name) or die $!;
    print {$fh} $text;
    close $fh;
}
put('launcher.rml', '<rml><head><link type="text/rcss" href="launcher.rcss"/></head><body><!-- PXDE_SVG art.svg --></body></rml>');
put('launcher.rcss', 'body { color: red; }');
put('art.svg', '<svg width="1" height="1"><rect width="1" height="1"/></svg>');
my $source = PXDE::Launcher::View->document_source;
like $source, qr/color: red/, 'fresh external RCSS';
like $source, qr/<svg width="1"/, 'inline SVG from local file';
put('launcher.rcss', 'body { color: blue; }');
like PXDE::Launcher::View->document_source, qr/color: blue/, 'stylesheet edit read';
put('art.svg', '<svg width="2" height="2"><rect width="2" height="2"/></svg>');
like PXDE::Launcher::View->document_source, qr/<svg width="2"/, 'SVG edit read';
done_testing;
