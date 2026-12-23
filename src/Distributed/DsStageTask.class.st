"
I am one task of a stage: its piece, and the number of the program to run on it. I travel to the worker, run there and answer a DsStageResult.
"
Class {
	#name : 'DsStageTask',
	#superclass : 'Object',
	#instVars : [
		'programId',
		'branch',
		'piece',
		'name',
		'directoryName'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsStageTask class >> program: aProgram branch: anInteger piece: aPiece name: aString directory: aDirectoryName [

	^ self new
		  setProgramId: aProgram id
		  branch: anInteger
		  piece: aPiece
		  name: aString
		  directory: aDirectoryName;
		  yourself
]

{ #category : 'accessing' }
DsStageTask >> label [

	^ name
]

{ #category : 'operations' }
DsStageTask >> runOn: aWorker [

	| run |
	run := aWorker newRunIn: directoryName.
	run name: name.
	^ (aWorker programAt: programId) run: piece branch: branch in: run
]

{ #category : 'initialization' }
DsStageTask >> setProgramId: anInteger branch: aBranchNumber piece: aPiece name: aString directory: aDirectoryName [

	programId := anInteger.
	branch := aBranchNumber.
	piece := aPiece.
	name := aString.
	directoryName := aDirectoryName
]
