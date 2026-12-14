/*
 * Copyright (c) 2026 Sergiy Trushel <st@sttek.com>
 */

// Unit tests for the plugin's shared code. Built as a console app that links the
// EmptyVoid shared-code library, so the JucePlugin_* macros here are the real ones.

#include <JuceHeader.h>
#include "BinaryData.h"
#include "../Source/PluginProcessor.h"

namespace
{
    constexpr int fourCC (const char (&s)[5])
    {
        return (s[0] << 24) | (s[1] << 16) | (s[2] << 8) | s[3];
    }

    juce::AudioProcessor::BusesLayout makeLayout (juce::AudioChannelSet in, juce::AudioChannelSet out)
    {
        juce::AudioProcessor::BusesLayout layout;
        if (! in.isDisabled())
            layout.inputBuses.add (in);
        layout.outputBuses.add (out);
        return layout;
    }

    juce::MidiBuffer someMidi()
    {
        juce::MidiBuffer midi;
        midi.addEvent (juce::MidiMessage::noteOn (1, 60, (juce::uint8) 100), 0);
        midi.addEvent (juce::MidiMessage::programChange (1, 5), 10);
        midi.addEvent (juce::MidiMessage::controllerEvent (1, 7, 127), 20);
        midi.addEvent (juce::MidiMessage::noteOff (1, 60), 63);
        return midi;
    }
}

//==============================================================================
class EmptyVoidTests final : public juce::UnitTest
{
public:
    EmptyVoidTests() : juce::UnitTest ("Empty Void", "EmptyVoid") { }

    void runTest() override
    {
        beginTest ("Plugin identity is stable");
        {
            // Hosts identify the plugin by these codes (AU subtype/manufacturer, VST3 class ID).
            // If this fails, existing DAW projects will no longer find the plugin.
            expectEquals ((int) JucePlugin_PluginCode, fourCC ("Sp00"));
            expectEquals ((int) JucePlugin_ManufacturerCode, fourCC ("Stro"));
            expectEquals (juce::String (JucePlugin_Name), juce::String ("Empty Void"));
        }

        beginTest ("Reports itself as a MIDI-in synth with no MIDI out");
        {
            EmptyVoidAudioProcessor p;
            expect (p.acceptsMidi());
            expect (! p.producesMidi());
            expect (! p.isMidiEffect());
            expectEquals (p.getTailLengthSeconds(), 0.0);
            expectEquals (p.getName(), juce::String ("Empty Void"));
            expectEquals (p.getTotalNumInputChannels(), 0);
        }

        beginTest ("Bus layouts: mono or stereo out, no audio in");
        {
            EmptyVoidAudioProcessor p;
            const auto none = juce::AudioChannelSet::disabled();
            expect (p.checkBusesLayoutSupported (makeLayout (none, juce::AudioChannelSet::stereo())));
            expect (p.checkBusesLayoutSupported (makeLayout (none, juce::AudioChannelSet::mono())));
            expect (! p.checkBusesLayoutSupported (makeLayout (none, juce::AudioChannelSet::create5point1())));
            expect (! p.checkBusesLayoutSupported (makeLayout (juce::AudioChannelSet::stereo(), juce::AudioChannelSet::stereo())));
        }

        for (const int numChannels : {1, 2})
        {
            for (const int blockSize : {1, 64, 512, 4096})
            {
                beginTest ("processBlock outputs silence and swallows MIDI ("
                           + juce::String (numChannels) + " ch, " + juce::String (blockSize) + " samples)");

                EmptyVoidAudioProcessor p;
                p.setPlayConfigDetails (0, numChannels, 48000.0, blockSize);
                p.prepareToPlay (48000.0, blockSize);

                juce::AudioBuffer<float> buffer (numChannels, blockSize);
                for (int ch = 0; ch < numChannels; ++ch)
                    juce::FloatVectorOperations::fill (buffer.getWritePointer (ch), 0.5f, blockSize);

                auto midi = someMidi();
                p.processBlock (buffer, midi);

                expectEquals (buffer.getMagnitude (0, blockSize), 0.0f);
                expect (midi.isEmpty(), "MIDI buffer should be empty after processBlock");

                p.releaseResources();
            }
        }

        beginTest ("One program, with a name");
        {
            // The VST3 validator ("Scan Programs") fails a program without a name
            EmptyVoidAudioProcessor p;
            expectEquals (p.getNumPrograms(), 1);
            expectEquals (p.getCurrentProgram(), 0);
            expect (p.getProgramName (0).isNotEmpty(), "program 0 has no name");
        }

        beginTest ("State is empty and restoring junk is harmless");
        {
            EmptyVoidAudioProcessor p;
            juce::MemoryBlock state;
            p.getStateInformation (state);
            expectEquals ((int) state.getSize(), 0);

            const char junk[] = "not a valid state";
            p.setStateInformation (junk, (int) sizeof (junk));
            p.setStateInformation (nullptr, 0);
        }

        beginTest ("Embedded background image decodes");
        {
            auto image = juce::ImageCache::getFromMemory (EmptyVoidResources::background_png,
                                                          EmptyVoidResources::background_pngSize);
            expect (image.isValid());
        }

        beginTest ("Editor opens at 512x256");
        {
            EmptyVoidAudioProcessor p;
            expect (p.hasEditor());
            std::unique_ptr<juce::AudioProcessorEditor> editor (p.createEditor());
            expect (editor != nullptr);
            expectEquals (editor->getWidth(), 512);
            expectEquals (editor->getHeight(), 256);

            // Render once to exercise paint()
            auto snapshot = editor->createComponentSnapshot (editor->getLocalBounds());
            expect (snapshot.isValid());
        }
    }
};

static EmptyVoidTests emptyVoidTests;

//==============================================================================
int main()
{
    juce::ScopedJuceInitialiser_GUI juceInit;

    juce::UnitTestRunner runner;
    runner.setAssertOnFailure (false);
    runner.runTestsInCategory ("EmptyVoid");

    int failures = 0;
    for (int i = 0; i < runner.getNumResults(); ++i)
        failures += runner.getResult (i)->failures;

    return failures == 0 ? 0 : 1;
}
