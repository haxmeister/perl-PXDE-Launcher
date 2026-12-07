package PXDE::Launcher::Window;
use v5.36;
use Carp qw(croak);
use Scalar::Util qw(weaken);
use RmlUi 0.06;
use RmlUi::Input qw(KI_UP KI_DOWN KI_RETURN KI_NUMPADENTER KI_ESCAPE);
use PXDE::Launcher::View;

sub new ($class, %opt) {
    my $launcher = delete $opt{launcher} // croak 'launcher is required';
    croak 'launcher needs a Linux::Event loop' unless $launcher->loop;
    my $name = delete($opt{name}) // 'pxde-launcher';
    my $hide_on_launch = delete($opt{hide_on_launch}) // 1;
    my $on_exit = delete $opt{on_exit};
    croak 'on_exit must be a code reference' if defined($on_exit) && ref($on_exit) ne 'CODE';
    my %window = (title => 'Applications', width => 580, height => 500,
        resizable => 1, %opt, hidden => 1);
    my $ctx = RmlUi::is_initialized()
        ? RmlUi::create_window($name, %window) : RmlUi::open_window(%window);
    my $self = bless { launcher => $launcher, context => $ctx, query => '',
        category => '', selected => 0, entries => [], categories => [],
        hide_on_launch => $hide_on_launch, on_exit => $on_exit }, $class;
    my $ok = eval {
        $self->{doc} = $ctx->load_document(PXDE::Launcher::View->document_path)
            or die "Cannot load launcher document\n";
        $self->_listen;
        $self->_rebuild;
        $self->{doc}->show;
        1;
    };
    if (!$ok) {
        my $error = $@;
        eval { $ctx->window->close };
        die $error;
    }
    return $self;
}
sub context ($self) { $self->{context} }
sub window ($self) { $self->{context}->window }
sub document ($self) { $self->{doc} }
sub selected_id ($self) {
    my $entry = $self->{entries}[$self->{selected}];
    return $entry ? $entry->id : undef;
}
sub _el ($self, $id) { $self->{doc}->get_element_by_id($id) }
sub _listen ($self) {
    my $weak = $self;
    weaken($weak);
    $self->_el('search')->add_event_listener(change => sub ($event) {
        return unless $weak;
        my $query = $event->{parameters}{value} // $event->{target}->get_attribute('value') // '';
        RmlUi::defer(sub { $weak->search($query) if $weak });
    });
    $self->{doc}->add_event_listener(keydown => sub ($event) {
        return unless $weak;
        my $key = $event->{parameters}{key_identifier} // 0;
        if ($key == KI_ESCAPE) {
            $event->stop_propagation if $event->is_interruptible;
            RmlUi::defer(sub { $weak->hide if $weak });
        } elsif ($event->{target}->id eq 'search' &&
                ($key == KI_UP || $key == KI_DOWN || $key == KI_RETURN || $key == KI_NUMPADENTER)) {
            $event->stop_propagation if $event->is_interruptible;
            RmlUi::defer(sub {
                return unless $weak;
                if ($key == KI_UP || $key == KI_DOWN) {
                    $weak->_select($weak->{selected} + ($key == KI_UP ? -1 : 1));
                } else {
                    $weak->activate;
                }
            });
        }
    }, 1); # Capture before the text widget consumes navigation keys.
    for my $slot (qw(categories apps)) {
        $self->_el($slot)->add_event_listener(click => sub ($event) {
            return unless $weak;
            return if ($event->{parameters}{button} // 0) != 0;
            my $el = $event->{target};
            while ($el && $el->id ne $slot) {
                if ($el->id =~ /\A(category|app)-([0-9]+)\z/) {
                    my ($kind, $index) = ($1, 0 + $2);
                    RmlUi::defer(sub {
                        return unless $weak;
                        if ($kind eq 'category' && $slot eq 'categories') {
                            my $item = $weak->{categories}[$index] or return;
                            $weak->category($item->{id});
                            $weak->_el('search')->focus;
                        } elsif ($kind eq 'app' && $slot eq 'apps') {
                            $weak->_select($index);
                            $weak->activate;
                        }
                    });
                    last;
                }
                $el = $el->parent_element;
            }
        });
    }
}
sub _rebuild ($self) {
    my @categories = ({id => '', label => 'All applications'}, $self->{launcher}->categories);
    $self->{category} = '' unless grep { $_->{id} eq $self->{category} } @categories;
    $self->{categories} = \@categories;
    $self->_el('categories')->set_inner_rml(PXDE::Launcher::View->category_markup(\@categories, $self->{category}));
    $self->_results;
}
sub _results ($self) {
    my @entries = $self->{launcher}->applications(query => $self->{query}, category => $self->{category});
    $self->{entries} = \@entries;
    $self->{selected} = 0;
    $self->_el('apps')->set_inner_rml(PXDE::Launcher::View->app_markup($self->{launcher}, \@entries));
    $self->_el('apps')->set_scroll_offset(0, 0);
    $self->_status('');
}
sub _status ($self, $text) {
    $self->_el('status')->set_inner_rml(PXDE::Launcher::View::escape($text));
}
sub search ($self, $query) {
    return if $query eq $self->{query};
    $self->{query} = $query;
    $self->_results;
}
sub category ($self, $id) {
    croak 'Unknown launcher category' unless grep { $_->{id} eq $id } @{$self->{categories}};
    $self->{category} = $id;
    $self->_rebuild;
}
sub refresh ($self) {
    $self->{launcher}->refresh;
    $self->{launcher}->icons->invalidate;
    $self->_rebuild;
}
sub _select ($self, $index) {
    my $last = $#{$self->{entries}};
    return if $last < 0;
    $index = 0 if $index < 0;
    $index = $last if $index > $last;
    $self->_el('app-' . $self->{selected})->set_attribute('class', 'app');
    $self->{selected} = $index;
    my $row = $self->_el("app-$index");
    $row->set_attribute('class', 'app selected');
    # Scroll only when the selected row is outside the visible list.
    $self->{context}->update;
    my $list = $self->_el('apps');
    my (undef, $top) = $list->bounding_box;
    my (undef, $height) = $list->client_size;
    my (undef, $y, undef, $h) = $row->bounding_box;
    my (undef, $offset) = $list->scroll_offset;
    $offset += $y - $top if $y < $top;
    $offset += $y + $h - ($top + $height) if $y + $h > $top + $height;
    $list->set_scroll_offset(0, $offset < 0 ? 0 : $offset);
}
sub activate ($self) {
    my $id = $self->selected_id // return;
    my %options;
    if (my $on_exit = $self->{on_exit}) {
        $options{on_exit} = sub ($process) { $on_exit->($id, $process) };
    }
    my $process = eval { $self->{launcher}->launch($id, %options) };
    if (!$process) {
        $self->_status("Cannot start application: $@");
        return;
    }
    $self->hide if $self->{hide_on_launch};
    return $process;
}
sub show ($self) {
    $self->window->show;
    $self->{context}->update;
    $self->_el('search')->focus;
}
sub hide ($self) { $self->window->hide }
sub close ($self) {
    $self->window->close if $self->{context}->is_valid;
}
sub draw ($self) {
    return unless $self->{context}->is_valid && $self->window->is_visible;
    $self->{context}->update or die "Launcher update failed\n";
    $self->{context}->render or die "Launcher render failed\n";
    return 1;
}
1;

__END__

=head1 NAME

PXDE::Launcher::Window - Show a desktop app launcher in RmlUi

=head1 SYNOPSIS

    my $ui = PXDE::Launcher::Window->new(launcher => $launcher);
    $ui->show;
    # The host pumps SDL events and calls draw when a frame is due.

=head1 DESCRIPTION

This class owns one native window, not the SDL event pump or the
Linux::Event loop. Make the launcher and window on the main thread.
If a native RmlUi runtime is already open, this adds another window.

=head1 METHODS

=head2 new(launcher => $launcher, %options)

Creates a hidden window. The launcher must have a Linux::Event loop.
Options include C<name> (the context name when opening an extra window),
C<width>, C<height>, C<title>, and C<x> and C<y> together.

C<hide_on_launch> defaults to true. Set it to 0 to keep the window open
when you start an app. C<on_exit> is an optional callback that receives
the desktop file ID and the process object when the child exits. The
host must keep the Linux::Event loop running to receive this notice.

=head2 show, hide, close

Show, hide, or destroy only this window. Hiding keeps its contents.
Call close before dropping the object. The host must remove any
borrowed event fd watch before closing the final native window.

=head2 context, window, document

Return the RmlUi handles. The host checks the window's close_requested
flag and decides when to close it.

=head2 draw

Update and render when visible. Call this outside RmlUi callbacks.
Returns true if a frame was drawn.

=head2 refresh

Rescan desktop files, clear the icon cache, and update the app list.

=head2 search($query), category($id), selected_id, activate

Filter the results, select a category (empty means all), get the
current app ID, or start the selected app. On success, activate
returns the process and hides the window unless hide_on_launch is false.
On setup failure, it shows an error.

=head1 LICENSE

MIT. Copyright 2026 Joshua S. Day.

=cut
