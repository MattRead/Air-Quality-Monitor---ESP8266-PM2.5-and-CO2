// =========================================================
// Air Quality Monitor Enclosure: ESP8266 + SCD41 + DC01 PM2.5
// Render in OpenSCAD (F6) and export as STL.
// Adjust dimensions below to match your exact breakout boards!
// =========================================================

/* [Enclosure Dimensions] */
box_w = 88;        // Inner width (mm)
box_h = 74;        // Inner height (mm)
box_d = 34;        // Inner depth (mm)
wall  = 2.4;       // Wall thickness (mm)
corner_r = 4;      // Outer corner radius

/* [Component Clearances] */
usb_w = 12;        // USB cutout width
usb_h = 8;         // USB cutout height
usb_z = 7;         // Distance from bottom inner floor to USB center

/* [Rendering Control] */
part = "both";     // Options: "body", "lid", "both"

$fn = 40;

// Rounded outer box helper
module rounded_box(w, h, d, r) {
    hull() {
        for (x = [r, w - r])
        for (y = [r, h - r])
            translate([x, y, 0])
                cylinder(h = d, r = r);
    }
}

// Ventilation slot pattern helper
module vent_slots(count, slot_w, slot_l, spacing, depth) {
    for (i = [0 : count - 1]) {
        translate([i * spacing, 0, 0])
            cube([slot_w, slot_l, depth], center = true);
    }
}

module main_body() {
    outer_w = box_w + wall * 2;
    outer_h = box_h + wall * 2;
    outer_d = box_d + wall;

    difference() {
        // Outer shell
        rounded_box(outer_w, outer_h, outer_d, corner_r);

        // Hollow interior
        translate([wall, wall, wall])
            rounded_box(box_w, box_h, box_d + 2, max(1, corner_r - wall));

        // 1. DC01 Bottom Intake Vents (Right side vertical channel)
        translate([outer_w - 28, -1, wall + 12])
            rotate([-90, 0, 0])
                vent_slots(4, 2.6, 16, 5.5, wall + 4);

        // 2. DC01 Top Exhaust Vents (Right side vertical channel)
        translate([outer_w - 28, outer_h + 1, wall + 12])
            rotate([-90, 0, 0])
                vent_slots(4, 2.6, 16, 5.5, wall + 4);

        // 3. SCD41 Side Intake Vents (Lower-left cool zone)
        translate([-1, 14, wall + 12])
            rotate([0, 90, 0])
                vent_slots(4, 14, 2.5, 5.5, wall + 4);

        // 4. Front Face Vents for SCD41 (Optional passive air exchange)
        translate([16, 18, -1])
            vent_slots(4, 2.4, 12, 5.5, wall + 3);

        // 5. ESP8266 Heat Exhaust Vents (Top-left)
        translate([16, outer_h + 1, wall + 12])
            rotate([-90, 0, 0])
                vent_slots(4, 2.5, 14, 5.5, wall + 4);

        // 6. USB Power Cutout (Left side wall)
        translate([-1, wall + usb_z + 18, wall + 6])
            cube([wall + 3, usb_h, usb_w], center = false);
    }

    // Internal thermal divider wall between ESP8266/SCD41 and DC01
    // Keeps DC01 vertical convection channel separate
    translate([outer_w - 36, wall, wall])
        cube([1.6, box_h, box_d - 4]);

    // Low thermal baffle separating SCD41 (bottom) from ESP8266 (top)
    translate([wall, wall + 28, wall])
        cube([box_w - 36, 1.6, box_d - 10]);

    // Screw/Corner Stand-off bosses inside for lid alignment
    for (x = [wall + 3, outer_w - wall - 3])
    for (y = [wall + 3, outer_h - wall - 3]) {
        translate([x, y, wall])
            cylinder(h = box_d - 2.2, d = 5);
    }
}

module snap_lid() {
    outer_w = box_w + wall * 2;
    outer_h = box_h + wall * 2;
    lip_t   = 1.6;
    lip_tol = 0.25; // Clearance for friction fit

    // Flat back plate
    rounded_box(outer_w, outer_h, wall, corner_r);

    // Inner friction-fit lip
    difference() {
        translate([wall + lip_tol, wall + lip_tol, wall])
            rounded_box(box_w - lip_tol * 2, box_h - lip_tol * 2, 3.0, max(1, corner_r - wall));
        translate([wall + lip_tol + lip_t, wall + lip_tol + lip_t, wall - 0.1])
            rounded_box(box_w - (lip_tol + lip_t) * 2, box_h - (lip_tol + lip_t) * 2, 3.5, 1);
    }
}

// Render selected part(s)
if (part == "body") {
    main_body();
} else if (part == "lid") {
    snap_lid();
} else {
    main_body();
    translate([box_w + wall * 2 + 12, 0, 0])
        snap_lid();
}