"
I run a short DsStopCheck, so that each system and each version of Pharo that CI has does it.
"
Class {
	#name : 'DsStopCheckTest',
	#superclass : 'TestCase',
	#category : 'Distributed-Tests-Processes',
	#package : 'Distributed-Tests',
	#tag : 'Processes'
}

{ #category : 'accessing' }
DsStopCheckTest >> defaultTimeLimit [

	^ 5 minutes
]

{ #category : 'tests' }
DsStopCheckTest >> testNothingBreaksWhenProcessesAreStopped [

	| check report |
	check := DsStopCheck new.
	report := check run: 2.
	self assert: check isRight description: report
]
