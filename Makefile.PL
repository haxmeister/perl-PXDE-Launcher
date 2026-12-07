use v5.36;
use ExtUtils::MakeMaker;
die "PXDE::Launcher requires Linux\n" unless $^O eq 'linux';
WriteMakefile(
    NAME => 'PXDE::Launcher',
    VERSION_FROM => 'lib/PXDE/Launcher.pm',
    ABSTRACT_FROM => 'lib/PXDE/Launcher.pm',
    AUTHOR => 'Joshua S. Day',
    LICENSE => 'mit',
    MIN_PERL_VERSION => '5.036',
    PREREQ_PM => {
        'PXDE::DesktopEntry' => '0.001',
        'PXDE::IconTheme' => '0.001',
        'Linux::Event' => '0.120',
        'RmlUi' => '0.06',
    },
    TEST_REQUIRES => { 'Test::More' => 0 },
    META_MERGE => { 'meta-spec' => {version => 2}, resources => {
        repository => {type => 'git', url => 'https://github.com/haxmeister/perl-PXDE-Launcher.git',
            web => 'https://github.com/haxmeister/perl-PXDE-Launcher'},
        bugtracker => {web => 'https://github.com/haxmeister/perl-PXDE-Launcher/issues'},
    }},
);
