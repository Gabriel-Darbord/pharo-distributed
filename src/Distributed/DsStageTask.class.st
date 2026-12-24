"
I am one task of a stage: its piece, and the number of the program to run on it. I travel to the worker, run there and answer a DsStageResult.
"
Class {
	#name : 'DsStageTask',
	#superclass : 'Object',
	#instVars : [
		'programId',
		'piece',
		'name',
		'directoryName'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsStageTask class >> program: aProgram piece: aTaskPiece name: aString directory: aDirectoryName [

	^ self new
		  setProgramId: aProgram id
		  piece: aTaskPiece
		  name: aString
		  directory: aDirectoryName;
		  yourself
]

{ #category : 'accessing' }
DsStageTask >> label [

	^ name
]

{ #category : 'running' }
DsStageTask >> runOn: aWorker [

	| run |
	run := aWorker newRunIn: directoryName.
	run name: name.
	^ (aWorker programAt: programId) run: piece in: run
]

{ #category : 'initialization' }
DsStageTask >> setProgramId: anInteger piece: aTaskPiece name: aString directory: aDirectoryName [

	programId := anInteger.
	piece := aTaskPiece.
	name := aString.
	directoryName := aDirectoryName
]
