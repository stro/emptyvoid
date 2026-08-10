/*
 * Copyright (c) 2026 Sergiy Trushel <st@sttek.com>
 */

#pragma once

#include <JuceHeader.h>
#include "PluginProcessor.h"

//==============================================================================
/**
*/
class EmptyVoidAudioProcessorEditor  : public juce::AudioProcessorEditor
{
public:
    EmptyVoidAudioProcessorEditor (EmptyVoidAudioProcessor&);
    ~EmptyVoidAudioProcessorEditor() override;

    //==============================================================================
    void paint (juce::Graphics&) override;
    void resized() override;

private:
    EmptyVoidAudioProcessor& audioProcessor;

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR (EmptyVoidAudioProcessorEditor)
};
