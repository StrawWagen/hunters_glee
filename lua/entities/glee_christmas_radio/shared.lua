ENT.Type = "anim"
ENT.Base = "swepts_radio_old"

-- CREDITS!
-- Christmas stations by ANOT

ENT.PrintName = "Christmas Radio"
ENT.Author = "StrawWagen"
ENT.Purpose = "Play some festive music."
ENT.Instructions = "Hold E to tune it, or pick it up."
ENT.Category = "Hunter's Glee"
ENT.Spawnable = true

-- paths are under sound/
local stations = {
    { name = "ANOT: Baby It's Cold Outside",                        path = "hunters_glee/music/ANOT/babyitscoldoutside.mp3" },
    { name = "ANOT: Happy Holiday",                                 path = "hunters_glee/music/ANOT/happyholiday.mp3" },
    { name = "ANOT: Have Yourself a Merry Little Christmas",        path = "hunters_glee/music/ANOT/haveyourselfamerrylittlechristmas.mp3" },
    { name = "ANOT: It's Beginning to Look a Lot Like Christmas",   path = "hunters_glee/music/ANOT/its beginning to look alot like christmas.mp3" },
    { name = "ANOT: It's the Most Wonderful Time of the Year",      path = "hunters_glee/music/ANOT/itsthemostwonderfultimeoftheyear.mp3" },
    { name = "ANOT: Let It Snow",                                   path = "hunters_glee/music/ANOT/letitsnow2.mp3" },
    { name = "ANOT: Man With the Bag",                              path = "hunters_glee/music/ANOT/man with the bag.mp3" },
    { name = "ANOT: Mele Kalikimaka",                               path = "hunters_glee/music/ANOT/mele kalikimaka.mp3" },
    { name = "ANOT: Santa Claus Is Coming to Town",                 path = "hunters_glee/music/ANOT/santaclausiscomingtotown.mp3" },
    { name = "ANOT: Sleigh Ride",                                   path = "hunters_glee/music/ANOT/sleighride.mp3" },
    { name = "ANOT: The Christmas Song",                            path = "hunters_glee/music/ANOT/thechristmassong (non sick version).mp3" },
    { name = "ANOT: White Christmas",                               path = "hunters_glee/music/ANOT/whitechristmas.mp3" },
}

function ENT:SetupStations()
    self.Stations = stations

end
