"
I am one task of a stage: its piece, and the number of the program to run on it. I travel to the worker, run there and answer a DsStageResult.
"
Class {
	#name : 'DsStageTask',
	#superclass : 'Object',
	#instVars : [
		'programId',
		'piece',
		'stage',
		'partition',
		'directoryName'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsStageTask class >> program: aProgram piece: aTaskPiece stage: stageNumber partition: index directory: aDirectoryName [

	^ self new
		  setProgramId: aProgram id
		  piece: aTaskPiece
		  stage: stageNumber
		  partition: index
		  directory: aDirectoryName;
		  yourself
]

{ #category : 'accessing' }
DsStageTask >> label [

	^ '{1}-{2}' format: {
			  stage.
			  partition }
]

{ #category : 'running' }
DsStageTask >> runOn: aWorker [

	| run |
	run := aWorker newRunIn: directoryName.
	run
		name: self label;
		partition: partition.
	^ (aWorker programAt: programId) run: piece in: run
]

{ #category : 'initialization' }
DsStageTask >> setProgramId: anInteger piece: aTaskPiece stage: stageNumber partition: index directory: aDirectoryName [

	programId := anInteger.
	piece := aTaskPiece.
	stage := stageNumber.
	partition := index.
	directoryName := aDirectoryName
]
