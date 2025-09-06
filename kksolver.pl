#!/usr/bin/perl
use Data::Dumper;
use POSIX qw(floor);

my %rowans;
my %rowref;
my @groups;
my %group_options;
my @groupmembers;
print "What is the highest number (grid size)? ";
my $range = <STDIN>;
chomp $range;
my $gridsize = $range*$range;
my $numlist = "1";
for (my $g = 2; $g <= $range; $g++ ) {
  $numlist .= "$g";
}
# x is column, y is row
# this seems wrong, but x coordinates are on a
# row, so each is at a different column position,
# and vice versa
print "Which operations (list without spaces)? ";
my $ops = <STDIN>;
chomp $ops;
for (my $y = 1; $y <= $range; $y++) {
    for (my $x = 1; $x <= $range; $x++) {
        $rowref{$y}{$x} = 0;
        $rowans{$y}{$x} = $numlist;
    }
}

while (&hashsum(\%rowref, $gridsize) == 0) {
    print "Enter total and group (e.g. 46/1.1,1.2,2.1): ";
    my $input = <STDIN>;
    chomp $input;
    while ($input !~ /\d+\/\d\.\d(,\d\.\d)*/) {
        print "Format incorrect ([total]/[row(top to bottom)].[column(left to right)]...).  Type q to quit: ";
        $input = <STDIN>;
        chomp $input;
        if ($input eq "q") {
            exit;
        }
    }
    my ($total, $cellist) = split(/\//, $input);

    push(@groups, $total);
    my $curgroup = scalar @groups;
    chomp $cellist;
    my @cells = split(/,/, $cellist);
    foreach my $cell (@cells) {
        my @coord = split(/\./, $cell);
        my $y = $coord[0];
        my $x = $coord[1];
        
        if ($rowref{$y}{$x} == 0) {
            $rowref{$y}{$x} = $curgroup;
            if (!defined $groupmembers[$curgroup-1]) {
                $groupmembers[$curgroup-1][0] = "$y.$x";
            } else {
                push(@{ $groupmembers[$curgroup-1] }, "$y.$x");
            }
        } else {
            print "Cell $y.$x has already been entered.  To reset grid type 'reset', otherwise hit <enter> to retype total and group: ";
            my $res = <STDIN>;
            chomp $res;
            if ($res eq "reset") {
                foreach my $yy (keys %rowref) {
                    foreach my $xx (keys %{$rowref{$yy}}) {
                        $rowref{$yy}{$xx} = 0;
                    }
                }
                undef @groups;
                undef @groupmembers;
            }
            last;
        }
    }
}

while (&printgrid(\%rowans) == 0) {
    #analyze group info into group options hash
    for (my $g = 0; $g < scalar @groups; $g++) {
        my @memlist = @{$groupmembers[$g]};
        my @opers = split(//, $ops);
        my @groupinfo;
        #Any single member cell is the number
        if (scalar @memlist == 1) {
            my $address = $memlist[0];
            my ($y, $x) = split(/\./, $address);
            my $num = $groups[$g];
            $rowans{$y}{$x} = $num;
            &stripRC($address,$y,$x,$num,\%rowans);
        #Cell groups >2 can only be +*
        } elsif (scalar @memlist > 2) {
            foreach my $o (@opers) {
                if (($o eq "+") || ($o eq "*")) {
                    if (!defined $groupinfo[0]) {
                        $groupinfo[0] = $o;
                    } else {
                        $groupinfo[0] .= $o;
                    }
                }
            }
        #2 cell groups
        } else {
            my ($y,$x);
            $groupinfo[0] = $ops;
            my $cellone = $memlist[0];
            my ($oney, $onex) = split(/\./, $cellone);
            my $celltwo = $memlist[1];
            my ($twoy, $twox) = split(/\./, $celltwo);
            if ($oney == $twoy) {
                $y = $oney;
                $x = 0;
            } elsif ($onex == $twox) {
                $x = $onex;
                $y = 0;
            } else {
                print "Cells $cellone and $celltwo not adjacent.  Cannot solve.";
                exit;
            }
            my $rangeone = $rowans{$oney}{$onex};
            my $rangetwo = $rowans{$twoy}{$twox};
            my $num = $groups[$g];
            my ($addone, $addtwo, $subone, $subtwo, $mulone, $multwo, $divone, $divtwo);
            if ($ops =~ /\+/) {
                ($addone, $addtwo) = &pairtest($rangeone, $rangetwo, $num, "add");
            }
            if ($ops =~ /\-/) {
                ($subone, $subtwo) = &pairtest($rangeone, $rangetwo, $num, "sub");
            }
            if ($ops =~ /\*/) {
                ($mulone, $multwo) = &pairtest($rangeone, $rangetwo, $num, "mul");
            }
            if ($ops =~ /\//) {
                ($divone, $divtwo) = &pairtest($rangeone, $rangetwo, $num, "div");
            }
            $rowans{$oney}{$onex} = &consolidate($addone, $subone, $mulone, $divone);
            $rowans{$twoy}{$twox} = &consolidate($addtwo, $subtwo, $multwo, $divtwo);
            if (length($rowans{$oney}{$onex}) == 1) {
                &stripRC("$oney.$onex", $oney, $onex, $rowans{$oney}{$onex}, \%rowans);
                &stripRC("$twoy.$twox", $twoy, $twox, $rowans{$twoy}{$twox}, \%rowans);
            } elsif (length($rowans{$oney}{$onex}) == 2 && ($rowans{$oney}{$onex} eq $rowans{$twoy}{$twox})) {
                my @nums = split(//, $rowans{$oney}{$onex});
                foreach my $num (@nums) {
                    &stripRC("$oney.$onex,$twoy.$twox", $y, $x, $num, \%rowans);
                }
            }
        }

    }
    my $curstate = &printgrid(\%rowans);
    if ($curstate == -1) {
        print "\nPuzzle not solvable.\n";
        exit;
    } elsif ($curstate == 1) {
        &printgrid(\%rowans);
        print "\nDone.\n";
        exit;
    }
}

sub hashsum {
    my ($ref, $target) = @_;
    my $total = 0;
    my %hash = %$ref;
    my $size = keys %hash;
    for (my $y = 1; $y <= $size; $y++) {
        for (my $x = 1; $x <= $size; $x++) {
            if ($hash{$y}{$x} > 0) {
                $total++;
            }
        }
    }
    if ($total == $target) {
        return 1;
    } else {
        return 0;
    }
}

sub stripRC {
    my ($safe, $y, $x, $num, $ansref) = @_;
    my $count = keys %{$ansref};
    if ($x != 0) {
        for (my $row = 1; $row <= $count; $row++) {
            my $cell = "$row\.$x";
            if ($safe !~ /$cell/) {
                if ($ansref->{$row}->{$x} =~ /$num/) {
                    $ansref->{$row}->{$x} =~ s/$num//;
                }
            }
        }
    }
    if ($y != 0) {
        for (my $col = 1; $col <= $count; $col++) {
            my $cell = "$y\.$col";
            if ($safe !~ /$cell/) {
                if ($ansref->{$y}->{$col} =~ /$num/) {
                    $ansref->{$y}->{$col} =~ s/$num//;
                }
            }
        }
    }


} 

sub pairtest {
    my ($oneset, $twoset, $target, $op) = @_;
    my @one = split(//, $oneset);
    my @two = split(//, $twoset);
    my ($foundone, $foundtwo);
    foreach my $a (@one) {
        foreach my $b (@two) {
            if ($a != $b) {
                my $comp;
                if (($op eq "sub") || ($op eq "div")) {
                   if ($a > $b) {
                        if ($op eq "sub") {
                            $comp = $a - $b;
                        } else {
                            if ($a % $b == 0) {
                                $comp = $a / $b;
                            } else {
                                $comp = 0;
                            }
                        }
                        if ($comp == $target) {
                            $foundone .= "$a";
                            $foundtwo .= "$b";
                        }
                   } else {
                        if ($op eq "sub") {
                            $comp = $b - $a;
                        } else {
                            if ($b % $a == 0) {
                                $comp = $b / $a;
                            } else {
                                $comp = 0;
                            }
                        }
                        if ($comp == $target) {
                            $foundone .= "$a";
                            $foundtwo .= "$b";                          
                        }
                   }
                } 
                else {
                    if ($op eq 'mul') {
                        $comp = $a * $b;
                    } else {
                        $comp = $a + $b;
                    }
                    if ($comp == $target) {
                        $foundone .= "$a";
                        $foundtwo .= "$b";
                    }
                }
            }
        }
    }
    return ($foundone, $foundtwo);
}

sub consolidate {
    my ($one, $two, $three, $four) = @_;
    my $full;
    if (defined $one) {
        $full .= $one;
    }
    if (defined $two) {
        $full .= $two;
    }
    if (defined $three) {
        $full .= $three;
    }
    if (defined $four) {
        $full .= $four;
    }
    my %list;
    foreach my $item (split(//, $full)) {
        $list{$item} = 1;
    }
    my $result;
    foreach my $num (sort keys %list) {
        $result .= $num;
    }
    return($result);
}

sub printgrid {
    # Index hashes are for finding numbers that 
    # are only possible in one cell
    my %rowindx;
    my %colindx;
    # Numcount counts total numbers possible in cells
    # This is used to figure out if we're done or if
    # there's been an error (no number possible for a cell)
    my $numcount = 0;
    my ($gridref) = @_;
    system("clear");
    my $grid = keys %{$gridref};
    for (my $y = 1; $y <= $grid; $y++) {
        for (my $x =1; $x <= $grid; $x++) {
            my $list = $gridref->{$y}->{$x};
            foreach my $digit (split(//, $list)) {
                $rowindx{$y}{$digit} .= "$x";
                $colindx{$x}{$digit} .= "$y";
            }
            my $len = length($list);
            $numcount += $len;
            #Regardless of range, put in apacing to 
            #accommodate 9
            my $diff = 10-$len;
            my $space = floor($diff/2);
            my $spaces;
            for ($s=0; $s<$space; $s++) {
                $spaces .= " ";
            }
            print $spaces . $list . $spaces;
            if ($diff % 2 == 1) {
                print " ";
            }
        }
        print "\n";
    }
    foreach my $y (%rowindx) {
        foreach my $digit (%{$rowindx{$y}}) {
            if (length($rowindx{$y}{$digit}) == 1) {
                my $x = $rowindx{$y}{$digit};
                if (length($gridref->{$y}{$x}) > 1) {
                    &stripRC("$y.$x", $y, 0, $digit, $gridref);                       
                }
            } 
        }
    }
    foreach my $x (%colindx) {
        foreach my $digit (%{$colindx{$x}}) {
            if (length($colindx{$x}{$digit}) == 1) {
                my $y = $colindx{$x}{$digit};
                if (length($gridref->{$y}{$x}) > 1) {
                    &stripRC("$y.$x", 0, $x, $digit, $gridref);                       
                }
            } 
        }
    }
    my $finished = $range*$range;
    if ($finished == $numcount) {
        #the numbers in the grid match the number of cells
        return 1;
    }
    elsif ($finished < $numcount) {
        #the numbers in the grid are more than the number of cells 
        return 0;
    } else {
        #the numbers in the grid are fewer than the number of cells
        return -1;
    }
}