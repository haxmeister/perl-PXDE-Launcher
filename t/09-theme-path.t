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
done_testing;
