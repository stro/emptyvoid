/*
 * Copyright (c) 2026 Sergiy Trushel <st@sttek.com>
 */

#include "PluginProcessor.h"
#include "PluginEditor.h"

//==============================================================================
// A synth: no audio input bus, one output bus that only ever carries silence
EmptyVoidAudioProcessor::EmptyVoidAudioProcessor()
    : AudioProcessor (BusesProperties().withOutput ("Output", juce::AudioChannelSet::stereo(), true))
{
}

EmptyVoidAudioProcessor::~EmptyVoidAudioProcessor()
{
}

//==============================================================================
const juce::String EmptyVoidAudioProcessor::getName() const
{
    return "Empty Void";
}

bool EmptyVoidAudioProcessor::acceptsMidi() const
{
    return true;
}

bool EmptyVoidAudioProcessor::producesMidi() const
{
    return false;
}

bool EmptyVoidAudioProcessor::isMidiEffect() const
{
    return false;
}

double EmptyVoidAudioProcessor::getTailLengthSeconds() const
{
    return 0.0;
}

int EmptyVoidAudioProcessor::getNumPrograms()
{
    return 1;
}

int EmptyVoidAudioProcessor::getCurrentProgram()
{
    return 0;
}

void EmptyVoidAudioProcessor::setCurrentProgram (int /*index*/)
{
}

const juce::String EmptyVoidAudioProcessor::getProgramName (int /*index*/)
{
    // The one program must have a name: the VST3 validator fails a program without one
    return "Default";
}

void EmptyVoidAudioProcessor::changeProgramName (int /*index*/, const juce::String& /*newName*/)
{
}

//==============================================================================
void EmptyVoidAudioProcessor::prepareToPlay (double /*sampleRate*/, int /*samplesPerBlock*/)
{
}

void EmptyVoidAudioProcessor::releaseResources()
{
}

bool EmptyVoidAudioProcessor::isBusesLayoutSupported (const BusesLayout& layouts) const
{
    // Accept mono or stereo output
    if (layouts.getMainOutputChannelSet() != juce::AudioChannelSet::mono()
        && layouts.getMainOutputChannelSet() != juce::AudioChannelSet::stereo())
        return false;

    // As a synth, we don't accept audio input
    if (layouts.getMainInputChannelSet() != juce::AudioChannelSet::disabled())
        return false;

    return true;
}

void EmptyVoidAudioProcessor::processBlock (juce::AudioBuffer<float>& buffer,
                                            juce::MidiBuffer& midiMessages)
{
    // Produce no audio: clear every channel the host handed us
    buffer.clear();

    // Consume MIDI messages but do nothing with them
    // This acts as a MIDI sink - MIDI goes in, nothing comes out
    midiMessages.clear();
}

//==============================================================================
juce::AudioProcessorEditor* EmptyVoidAudioProcessor::createEditor()
{
    return new EmptyVoidAudioProcessorEditor (*this);
}

bool EmptyVoidAudioProcessor::hasEditor() const
{
    return true;
}

//==============================================================================
void EmptyVoidAudioProcessor::getStateInformation (juce::MemoryBlock& /*destData*/)
{
}

void EmptyVoidAudioProcessor::setStateInformation (const void* /*data*/, int /*sizeInBytes*/)
{
}

//==============================================================================
// This creates new instances of the plugin
juce::AudioProcessor* JUCE_CALLTYPE createPluginFilter()
{
    return new EmptyVoidAudioProcessor();
}
