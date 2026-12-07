# PXDE::Launcher

Find, search, and start Linux desktop apps from Perl. This library is part
of PXDE, but it does not need the PXDE panel.

This first development checkpoint provides the app list and launch logic.
The graphical launcher is the next layer.

## Requirements

Linux, Perl 5.36 or newer, PXDE::DesktopEntry 0.001, PXDE::IconTheme 0.001,
Linux::Event 0.120, and RmlUi 0.06 or newer. Install the PXDE libraries
from their GitHub repositories if they are not yet on CPAN.

## Build and test

    perl Makefile.PL
    make test

## Find apps

    use v5.36;
    use PXDE::Launcher;
    my $launcher = PXDE::Launcher->new(theme => 'Tango');
    say $_->name for $launcher->applications(query => 'editor');

The app list respects desktop file visibility rules. Search matches names,
descriptions, keywords, and categories. Apps can appear in more than one
category. The launcher does not run a shell to start apps.

To start an app, pass a Linux::Event loop to the constructor and call
launch with the desktop file ID. Keep that loop running to collect the
child's exit status. Terminal apps need a terminal command prefix.

D-Bus activation is not yet supported. The launcher uses the Exec fallback
provided by PXDE::DesktopEntry. Apps without a usable Exec command may fail
to start.

Run perldoc PXDE::Launcher for the full method guide.

MIT license. Copyright 2026 Joshua S. Day.
