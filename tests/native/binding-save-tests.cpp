#include "BindingSave.h"
#include <algorithm>
#include <iostream>
#include <map>
#include <stdexcept>
#include <string>

// The list below does what the game's own calls do (bg3_dx11.exe, Patch 8): the clearer
// 0x14411eed0 empties a slot and drops it when it is the last, the setter 0x14411e850 writes one
// slot and grows the list up to it. Neither is known to fail there. The cases marked "fault"
// make them fail on purpose, to show that the player's file stays clean even then.
struct Live { int Player; int Event; std::string Key; };

struct FakeSlots {
    int Player = 0;
    std::map<int, std::vector<std::string>> Lists; // event -> slots, "" free
    std::string StuckKey;                          // fault: this key is never cleared
    std::string DeadKey;                           // fault: this key is never set
    int DeadSlot = -1;                             // fault: this slot is never set

    bool Mine(Live const& l) const { return l.Player == Player; }
    int32_t Count(Live const& l) const { auto it = Lists.find(l.Event); return it == Lists.end() ? 0 : (int32_t)it->second.size(); }
    bool Holds(Live const& l, int32_t slot) const { return Lists.at(l.Event).at(slot) == l.Key; }
    bool IsFree(Live const& l, int32_t slot) const { return Lists.at(l.Event).at(slot).empty(); }
    void Clear(Live const& l, int32_t slot) {
        if (l.Key == StuckKey) return;
        auto& list = Lists.at(l.Event);
        list.at(slot).clear();
        if (slot + 1 == (int32_t)list.size()) list.pop_back();
    }
    void Set(Live const& l, int32_t slot) {
        if (l.Key == DeadKey || slot == DeadSlot) return;
        auto& list = Lists[l.Event];
        if (slot >= (int32_t)list.size()) list.resize(slot + 1);
        list.at(slot) = l.Key;
    }
};

using Lists = std::map<int, std::vector<std::string>>;

void Check(bool ok, char const* message) { if (!ok) throw std::runtime_error(message); }

struct Run {
    FakeSlots Slots;
    std::vector<Live> Given;
    Lists File;
    bool WriterAnswer = true;
    bg3se::input::BindingSaveResult<Live> Save() {
        return bg3se::input::SaveWithoutLiveBindings(Given, Slots, 16, [&]() { File = Slots.Lists; return WriterAnswer; });
    }
};

int main() {
    try {
        {
            Run run{ { .Lists = { { 1, { "ctrl+c", "c" } }, { 2, { "", "ctrl+m" } } } }, { { 0, 1, "c" }, { 0, 2, "m" } } };
            run.Slots.Lists[2][0] = "m";
            auto before = run.Slots.Lists;
            auto result = run.Save();
            Check(result.Written && result.Saved, "an ordinary save is written");
            Check(run.File == Lists{ { 1, { "ctrl+c" } }, { 2, { "", "ctrl+m" } } }, "the file holds the player's keys only");
            Check(run.Slots.Lists == before && run.Given.size() == 2, "every key is back in its slot");
        }
        {
            Run run{ { .Lists = { { 1, { "ctrl+c", "c", "x" } } } }, { { 0, 1, "x" }, { 0, 1, "c" } } };
            auto before = run.Slots.Lists;
            run.Save();
            Check(run.File == Lists{ { 1, { "ctrl+c" } } } && run.Slots.Lists == before, "two keys of one event, last given first");
            std::swap(run.Given[0], run.Given[1]);
            run.Save();
            Check(run.File == Lists{ { 1, { "ctrl+c", "" } } } && run.Slots.Lists == before, "and first given first");
        }
        {
            Run run{ { .Lists = { { 1, { "ctrl+c", "p" } } } }, { { 0, 1, "c" }, { 1, 1, "c" } } };
            run.Save();
            Check(run.File == Lists{ { 1, { "ctrl+c", "p" } } }, "a key the player put in our slot is saved");
            Check(run.Given.size() == 1 && run.Given[0].Player == 1, "and is theirs; another player's keys are left alone");
        }
        {
            Run run{ { .Lists = { { 1, { "ctrl+c", "c" } } } }, { { 0, 1, "c" } } };
            run.WriterAnswer = false;
            auto result = run.Save();
            Check(result.Written && !result.Saved && run.Slots.Lists.at(1).at(1) == "c", "the writer's own failure is passed on, the key put back");
        }
        for (bool stuckFirst : { false, true }) {
            // fault: of two keys one cannot be taken out
            Run run{ { .Lists = { { 1, { "ctrl+c", "c" } }, { 2, { "ctrl+m", "m" } } } }, { { 0, 1, "c" }, { 0, 2, "m" } } };
            run.Slots.StuckKey = stuckFirst ? "c" : "m";
            auto before = run.Slots.Lists;
            auto result = run.Save();
            Check(!result.Written && !result.Saved && run.File.empty(), "a key still in its slot: nothing is written");
            Check(result.Stuck.size() == 1 && result.Stuck[0].Key == run.Slots.StuckKey, "and it is named");
            Check(run.Slots.Lists == before && run.Given.size() == 2 && result.Lost.empty(), "the key already taken out is back");
        }
        {
            // fault: the old slot does not take the key back
            Run run{ { .Lists = { { 1, { "ctrl+c", "c", "p", "" } } } }, { { 0, 1, "c" } } };
            run.Slots.DeadSlot = 1;
            auto result = run.Save();
            Check(result.Saved && result.Lost.empty() && run.Given.size() == 1, "a free slot is tried instead");
            Check(run.Slots.Lists.at(1) == std::vector<std::string>{ "ctrl+c", "", "p", "c" }, "and the player's keys stay");
        }
        {
            // fault: no slot takes the key back
            Run run{ { .Lists = { { 1, { "ctrl+c", "c" } }, { 2, { "ctrl+m", "m" } } } }, { { 0, 1, "c" }, { 0, 2, "m" } } };
            run.Slots.DeadKey = "c";
            auto result = run.Save();
            Check(result.Saved && run.File == Lists{ { 1, { "ctrl+c" } }, { 2, { "ctrl+m" } } }, "the file is right all the same");
            Check(result.Lost.size() == 1 && result.Lost[0].Key == "c", "the lost key is named");
            Check(run.Given.size() == 1 && run.Given[0].Key == "m", "and no longer taken for the mod's");
            Check(run.Slots.Lists == Lists{ { 1, { "ctrl+c" } }, { 2, { "ctrl+m", "m" } } }, "the rest is as before");
        }
        std::cout << "binding save tests passed\n";
        return 0;
    } catch (std::exception const& e) {
        std::cerr << "FAILED: " << e.what() << "\n";
        return 1;
    }
}
