-- CREDIT https://steamcommunity.com/sharedfiles/filedetails/?id=3835556860
-- the skeleton the baked anims are relative to, bone b is at index b + 1
-- parent, and each bone's rest position and rotation, local to its parent
-- a bone the anim doesn't move the position of sits at its rest position
terminator_Extras = terminator_Extras or {}
terminator_Extras.glee_StriderAnimSkeleton = {
    names = {
        "Combine_Strider.Body_Bone",
        "Combine_Strider.Shoulder_Bone_Right",
        "Combine_Strider.Leg_Right_Bone",
        "Combine_Strider.Leg_Right_Bone1",
        "Combine_Strider.Foot_Right",
        "Combine_Strider.Shoulder_Bone_Hind",
        "Combine_Strider.Leg_Hind_Bone",
        "Combine_Strider.Leg_Hind_Bone1",
        "Combine_Strider.Foot_Hind",
        "Combine_Strider.Shoulder_Bone_Left",
        "Combine_Strider.Leg_Left_Bone",
        "Combine_Strider.Leg_Left_Bone1",
        "Combine_Strider.Foot_Left",
        "Combine_Strider.Neck_Bone",
        "Combine_Strider.Head_Bone",
        "Combine_Strider.Gun_Bone1",
        "Combine_Strider.Gun_Bone2",
    },
    parent = { -1, 0, 0, 2, 3, 0, 0, 6, 7, 0, 0, 10, 11, 0, 13, 0, 15 },
    pos = { { 1.0376, -7.2357, 506.2765 }, { -20.4542, -10.9898, 20.5186 }, { -45.7386, -32.9954, 13.9702 }, { 185.4379, 0.0000, -0.0000 }, { 310.1228, 0.0000, 0.0000 }, { 4.9258, -13.2750, -14.1651 }, { 0.2361, -25.3921, -30.9783 }, { 194.6958, 0.0000, -0.0000 }, { 310.3803, 0.0000, -0.0000 }, { 22.2126, -13.4911, 17.7613 }, { 48.1335, -30.3307, 13.6671 }, { 187.9683, -0.0000, -0.0000 }, { 310.2588, -0.0000, -0.0000 }, { -1.0376, -12.6636, 47.8512 }, { 41.8258, -0.0000, -0.0000 }, { -1.0376, -26.3239, -3.2976 }, { 28.3924, 0.0000, -0.0000 } },
    quat = { { 0.707107, 0.000000, 0.000000, 0.707107 }, { 0.090207, 0.033758, -0.932214, 0.348855 }, { -0.570026, 0.785676, -0.215101, 0.107308 }, { -0.000000, 0.000000, -0.218822, 0.975765 }, { -0.728135, 0.641901, -0.233369, -0.057639 }, { -0.206180, 0.749105, -0.221797, 0.589184 }, { 0.616710, -0.352073, -0.613190, 0.345993 }, { 0.000000, 0.000000, 0.222204, 0.975000 }, { 0.523061, -0.480306, -0.520979, -0.473597 }, { 0.018692, 0.063084, -0.283482, 0.956718 }, { -0.230074, 0.121991, -0.569945, 0.779324 }, { -0.000000, 0.000000, -0.215685, 0.976463 }, { 0.250970, -0.069496, 0.724619, 0.638053 }, { -0.104575, -0.104575, -0.699331, 0.699331 }, { 0.376066, 0.376066, 0.598811, 0.598811 }, { 0.698301, -0.698301, 0.111248, 0.111248 }, { -0.572438, 0.415109, 0.415109, 0.572438 } },
}
