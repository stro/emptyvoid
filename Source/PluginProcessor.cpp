/*
 * Copyright (c) 2026 Sergiy Trushel <st@sttek.com>
 */

#include "PluginProcessor.h"
#include "PluginEditor.h"

//==============================================================================
EmptyVoidAudioProcessor::EmptyVoidAudioProcessor()
#ifndef JucePlugin_PreferredChannelConfigurations
     : AudioProcessor (BusesProperties()
                     #if ! JucePlugin_IsMidiEffect
                      #if ! JucePlugin_IsSynth
                       .withInput  ("Input",  juce::AudioChannelSet::stereo(), true)
                      #endif
                       .withOutput ("Output", juce::AudioChannelSet::stereo(), true)
                     #endif
                   )
#endif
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
   #if JucePlugin_ProducesMidiOutput
    return true;
   #else
    return false;
   #endif
}

bool EmptyVoidAudioProcessor::isMidiEffect() const
{
   #if JucePlugin_IsMidiEffect
    return true;
   #else
    return false;
   #endif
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

void EmptyVoidAudioProcessor::setCurrentProgram (int index)
{
}

const juce::String EmptyVoidAudioProcessor::getProgramName (int index)
{
    return {};
}

void EmptyVoidAudioProcessor::changeProgramName (int index, const juce::String& newName)
{
}

//==============================================================================
void EmptyVoidAudioProcessor::prepareToPlay (double sampleRate, int samplesPerBlock)
{
}

void EmptyVoidAudioProcessor::releaseResources()
{
}

#ifndef JucePlugin_PreferredChannelConfigurations
bool EmptyVoidAudioProcessor::isBusesLayoutSupported (const BusesLayout& layouts) const
{
  #if JucePlugin_IsMidiEffect
    juce::ignoreUnused (layouts);
    return true;
  #else
    // Accept mono or stereo output
    if (layouts.getMainOutputChannelSet() != juce::AudioChannelSet::mono()
        && layouts.getMainOutputChannelSet() != juce::AudioChannelSet::stereo())
        return false;

    // As a synth, we don't accept audio input
    if (layouts.getMainInputChannelSet() != juce::AudioChannelSet::disabled())
        return false;

    return true;
  #endif
}
#endif

void EmptyVoidAudioProcessor::processBlock (juce::AudioBuffer<float>& buffer,
                                                juce::MidiBuffer& midiMessages)
{
    juce::ScopedNoDenormals noDenormals;

    // Clear output buffer - produce no audio
    for (auto i = getTotalNumInputChannels(); i < getTotalNumOutputChannels(); ++i)
        buffer.clear (i, 0, buffer.getNumSamples());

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
void EmptyVoidAudioProcessor::getStateInformation (juce::MemoryBlock& destData)
{
}

void EmptyVoidAudioProcessor::setStateInformation (const void* data, int sizeInBytes)
{
}

//==============================================================================
// This creates new instances of the plugin
juce::AudioProcessor* JUCE_CALLTYPE createPluginFilter()
{
    return new EmptyVoidAudioProcessor();
}
